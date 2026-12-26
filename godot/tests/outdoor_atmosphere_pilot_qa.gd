extends SceneTree
## Actual next-gen Irish scene; baseline and pilot executed as separate entrypoint
## runs and compared externally. Headless tests verify numerical/state invariants,
## not rendered shader pixels or GPU timing.
const A=preload("res://scripts/outdoor_atmosphere_pilot.gd")
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	check(A.allowed(true,"forward_plus",false,true),"opt-in physical Forward+ permitted")
	check(not A.allowed(false,"forward_plus",false,true) and not A.allowed(true,"gl_compatibility",false,true) and not A.allowed(true,"forward_plus",true,true) and not A.allowed(true,"forward_plus",false,false),"off-by-default and all unsafe backend cases retain fallback")
	var low:=A.physical_state(300.0,43.0,.48)
	var high:=A.physical_state(8736.0,43.0,.48)
	var noon:=A.physical_state(300.0,75.0,0.0)
	var evening:=A.physical_state(300.0,8.0,0.0)
	check(low.molecular_density>high.molecular_density and low.aerosol_density>high.aerosol_density and high.extinction_per_m<low.extinction_per_m,"altitude reduces molecular and aerosol optical density")
	check(high.visibility_m>low.visibility_m*20.0 and high.effective_cover==0.0 and low.effective_cover>.0,"actual high-altitude observer above modeled cloud layer has longer clear-air visibility")
	check(noon.direct_transmittance>evening.direct_transmittance and evening.air_mass>noon.air_mass and high.direct_transmittance>low.direct_transmittance,"lower sun optical path attenuates direct daylight; high altitude less attenuation")
	for h in [0.0,300.0,1400.0,2900.0,8736.0,11000.0]:
		for e in [0.5,6.0,43.0,75.0,90.0]:
			var p:=A.physical_state(h,e,.48)
			check(p.direct_transmittance>0.0 and p.direct_transmittance<=1.0 and is_finite(p.visibility_m) and p.visibility_m>0.0,"finite positive physical daylight and visibility %.0fm %.1fdeg"%[h,e])
	var addon_root:="res://addons/clayjohn_clouds/"
	check(load(addon_root+"compute_cloud_backend.gd") is GDScript,"pinned compute backend parses")
	for kernel in ["clouds.glsl","sky-lut.glsl","transmittance-lut.glsl"]:
		var file:RDShaderFile=load(addon_root+kernel)
		var spirv:RDShaderSPIRV=file.get_spirv() if file!=null else null
		check(spirv!=null and spirv.get_stage_compile_error(RenderingDevice.SHADER_STAGE_COMPUTE).is_empty() and not spirv.get_stage_bytecode(RenderingDevice.SHADER_STAGE_COMPUTE).is_empty(),"actual imported compute SPIR-V "+kernel)
	var large:Texture3D=load(addon_root+"original_large.png")
	var small:Texture3D=load(addon_root+"original_small.png")
	check(large!=null and small!=null and large.get_width()==64 and large.get_height()==64 and large.get_depth()==64 and small.get_width()==32 and small.get_height()==32 and small.get_depth()==32,"original periodic 3D noise imported in actual texture resources")
	var settings:=root.get_node("PlayerSettings")
	check(settings.controls.has("outdoor_atmosphere") and settings.controls.outdoor_atmosphere.item_count==3,"three desktop-selectable real sky modes")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sky-setting="):
			settings.set_value("outdoor_atmosphere",int(arg.get_slice("=",1)),false)
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	await ticks(10)
	var pilot:OutdoorAtmospherePilot=g.world.get_node_or_null("OutdoorAtmospherePilot")
	var requested:=A.requested(g)
	check(is_instance_valid(pilot)==requested,"actual authored entrypoint respects pilot option")
	if is_instance_valid(pilot):
		check(pilot.sky_material.shader==A.SKY_SHADER and g.world.env.sky.sky_material==pilot.sky_material,"actual live environment uses pilot shader")
		check(pilot.latest.sun_lux>=8000.0 and pilot.latest.sun_lux<=112000.0 and pilot.latest.background_nits>0.0,"bounded calibrated actual lux and sky luminance")
		var original:Dictionary=pilot.latest.duplicate()
		var original_h:float=pilot.last_altitude
		var original_e:float=pilot.last_angle
		pilot.set_process(false)
		pilot.set_view(original_h,original_e,0.0)
		var q:=pilot.latest.duplicate()
		pilot.set_view(original_h+10.0,original_e+.01,3.0)
		check(pilot.latest==q,"small altitude/time changes do not churn radiance map")
		pilot.set_view(8736.0,43.0,0.0,true)
		check(pilot.latest.fog_density<original.fog_density and pilot.latest.sun_lux>=original.sun_lux,"actual environment/physical sun follow altitude optical state")
		if pilot.analytic:
			pilot.set_view(300.0,8.0,0.0,true)
			check(pilot.latest.sun_direction.y<.2 and pilot.sun.global_basis.z.is_equal_approx(pilot.latest.sun_direction) and pilot.latest.sun_lux<original.sun_lux,"analytic sky solar direction and actual direct sun aligned at dusk")
		pilot.set_view(original_h,original_e,0.0,true)
		print("ATMOSPHERE PILOT STATE ",JSON.stringify(pilot.latest))
	else:
		check(is_instance_valid(g.world.env.sky.sky_material),"baseline sky remains assigned")
	g.slow_enabled=false;g.aim_slider.value=0.0;g.power_slider.value=12.0
	g.launch();await ticks(360)
	check(g.tire.global_position.is_finite() and g.tire.linear_velocity.is_finite(),"actual natural player launch remains finite")
	var state:Dictionary={"position":LabTrace.vec(g.tire.global_position),"velocity":LabTrace.vec(g.tire.linear_velocity),"mass":g.tire.mass,"inertia":LabTrace.vec(g.tire.inertia),"score":g.stage_score,"hit_ids":g.career_hits.hits.keys(),"state":g.state}
	print("ATMOSPHERE NATURAL PHYSICS ",JSON.stringify(state))
	print("OUTDOOR ATMOSPHERE QA checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
