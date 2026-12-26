extends SceneTree
## Same actual Irish world and camera pose. Forward+ captures real selected
## options (including completed compute tiles). Compatibility mode first
## verifies unchanged production fallback; optional annotated lighting-only
## preview explicitly invokes the experiment on this nonphysical renderer.
const A=preload("res://scripts/outdoor_atmosphere_pilot.gd")
var output:=""
var g:Node3D
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(name:String,frames:=3)->void:
	RenderingServer.render_loop_enabled=true
	var times:Array[float]=[]
	for i in frames:
		var start:=Time.get_ticks_usec()
		await process_frame
		await RenderingServer.frame_post_draw
		times.append((Time.get_ticks_usec()-start)/1000.0)
	var image:=root.get_texture().get_image()
	print("ATMOSPHERE VIEW ",name," renderer=",RenderingServer.get_current_rendering_method()," pixels=",image.get_size()," software_wall_ms=",times," err=",image.save_png(output.path_join(name+".png")))
	RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	await ticks(30)
	var compat:=RenderingServer.get_current_rendering_method()=="gl_compatibility"
	var existing:OutdoorAtmospherePilot=g.world.get_node_or_null("OutdoorAtmospherePilot")
	if compat and existing!=null:print("FAIL Compatibility activated physical atmosphere");quit(3);return
	for child in g.get_children():
		if child is CanvasLayer:child.hide()
	g.set_process(false);g.set_physics_process(false)
	g.world.process_mode=Node.PROCESS_MODE_DISABLED
	# Fixed camera in actual native level: same pose and geometry for all views.
	var cam:=Camera3D.new();g.add_child(cam);cam.current=true;cam.fov=52.0;cam.near=.08
	var x:float=g.world.START-10.0
	cam.global_position=Vector3(x,g.world.height(x,0)+5.0,0.0)
	cam.look_at(cam.global_position+Vector3(24.0,0.0,-6.0),Vector3.UP)
	if not compat:cam.attributes=g.world.exposure
	var env:Environment=g.world.env
	var sun:DirectionalLight3D
	for child in g.world.get_children():
		if child is DirectionalLight3D:sun=child;break
	if not is_instance_valid(sun):quit(4);return
	var baseline:Material=env.sky.sky_material
	var baseline_sun:=sun.light_energy
	var baseline_background:=env.background_energy_multiplier
	var photo:Texture2D=load("res://assets/skies/sunflowers_puresky.hdr")
	if existing!=null:
		# Running actual desktop settings before/after is best done in separate
		# fresh processes; existing compute from selected profile remains live.
		g.world.process_mode=Node.PROCESS_MODE_INHERIT
		await snap("03-selected-desktop-atmosphere",80 if existing.compute_backend!=null else 4)
		if existing.compute_backend!=null:print("COMPUTE REAL DISPATCH tiles=",existing.compute_backend.dispatched_tiles," images=",existing.compute_backend.complete_images," active=",existing.compute_active," failed=",existing.compute_backend.failed)
		quit();return
	await snap("01-baseline-actual-sky")
	if compat:
		print("PASS real Compatibility game kept original Panorama material despite pilot CLI: ",baseline is PanoramaSkyMaterial)
		if "--preview-override" not in OS.get_cmdline_user_args():quit();return
	var atmosphere:=A.new();g.add_child(atmosphere)
	atmosphere.configure(env,sun,photo,300.0,0.0,false,true,.48)
	atmosphere.set_process(false)
	if compat:
		# The real desktop half-res pass renders black in Compatibility, so
		# this opt-in diagnostic reuses the exact functions with full-res
		# composition. This file must never be selected by production code.
		var diagnostic:=ShaderMaterial.new()
		diagnostic.shader=load("res://tests/atmosphere_compat_diagnostic.gdshader")
		for property in atmosphere.sky_material.shader.get_shader_uniform_list():
			var key:String=property.name
			diagnostic.set_shader_parameter(key,atmosphere.sky_material.get_shader_parameter(key))
		atmosphere.sky_material=diagnostic;env.sky.sky_material=diagnostic
		# Software GL does not use physical lux or physical camera exposure.
		# Translate the optical ratio to old dimensionless units solely for
		# this qualitative fixture; actual Compatibility runtime never does so.
		sun.light_energy=baseline_sun*float(atmosphere.latest.sun_lux)/atmosphere.source_lux
		env.background_energy_multiplier=baseline_background*float(atmosphere.latest.background_nits)/maxf(1.0,atmosphere.source_intensity)
	await snap("02-analytic-cloud-compat-preview" if compat else "02-analytic-cloud-desktop")
	atmosphere.set_view(300.0,8.0,0.0,true)
	if compat:sun.light_energy=baseline_sun*float(atmosphere.latest.sun_lux)/atmosphere.source_lux
	await snap("03-low-sun-compat-preview" if compat else "03-low-sun-desktop")
	quit()
