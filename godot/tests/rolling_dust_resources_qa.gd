extends SceneTree
## Small real Godot resource test: no world, renderer or gameplay trajectory.
## The separate tire_terrain_fx_qa exercises actual solver contact.
var assertions:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	assertions+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func run()->void:
	var child:=TireTerrainFX.rolling_presentation("GRASS",7.,.5,1.,.2075,.055,.36)
	var suv:=TireTerrainFX.rolling_presentation("GRASS",7.,.5,1.,.40,.265,19.)
	var giant:=TireTerrainFX.rolling_presentation("GRASS",7.,.5,1.,1.9,1.3,4700.)
	var dry:=TireTerrainFX.rolling_presentation("DIRT",7.,.5,1.,.2075,.055,.36)
	var slip:=TireTerrainFX.rolling_presentation("GRASS",20.,5.,4.,.2075,.055,.36)
	check(child.max_billboard_diameter_m<.30 and child.alpha<.24,"small child bicycle ordinary dust subtends less than its actual diameter and alpha is subtle")
	check(suv.quad_m>child.quad_m and suv.alpha>child.alpha and giant.quad_m>=suv.quad_m and giant.alpha>=suv.alpha and giant.max_billboard_diameter_m<1.,"actual larger tire dimensions and mass scale plume but bounded world size")
	check(dry.alpha>child.alpha and slip.alpha>child.alpha and slip.velocity_max_mps>child.velocity_max_mps,"dry soil vs grass and increased true slip/load/speed yield stronger ordinary visual-only dust")
	for low in [false,true]:
		var fx:=TireTerrainFX.new();root.add_child(fx);fx.initialize(low);fx.build_rolling_dust()
		var p:=fx.dust;var expected:=22 if low else 42
		check(fx.get_child_count()==1 and p is CPUParticles3D and p.mesh is QuadMesh,"single real soft dust emitter; no solid rolling particle meshes (low=%s)"%low)
		check(p.amount==expected and is_equal_approx(p.lifetime,.82) and p.local_coords==false,"original billboard budget, lifetime and world coordinates")
		check(p.mesh.size==Vector2(.44,.44) and p.mesh.material==fx.dust_material and fx.dust_material.shader.resource_path=="res://shaders/impact_dust.gdshader","original dust quad and alpha shader retained")
		check(p.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and "depth_draw_never" in fx.dust_material.shader.code and "ALPHA=soft" in fx.dust_material.shader.code,"dust has soft alpha and no particle shadows/depth occlusion")
		check(p.spread==24.0 and is_equal_approx(p.initial_velocity_min,.8) and is_equal_approx(p.initial_velocity_max,3.) and p.gravity==Vector3(0,.15,0),"original fine dust dynamics retained")
		for kind in ["GRASS","DIRT"]:
			for speed in [1.,25.,100.]:
				var profile:=TireTerrainFX.profile(kind,speed,speed*.3,8.,low)
				check(profile.clumps==0 and profile.dust==expected and profile.backend=="dust_billboard_only","no solid clump at %s %.0f m/s (low=%s)"%[kind,speed,low])
		check(TireTerrainFX.profile("GRASS",.1,0.,1.,low).is_empty() and TireTerrainFX.profile("GRASS",10.,1.,0.,low).is_empty(),"no continuous emission while stationary or unloaded")
		check(TireTerrainFX.profile("POWDER",10.,1.,1.,low).is_empty() and TireTerrainFX.profile("WATER",10.,1.,1.,low).is_empty() and TireTerrainFX.profile("LAVA",10.,1.,1.,low).is_empty(),"special terrain effects remain separate")
		var hit:=fx.rock_hit(Vector3.ZERO,Vector3(8,0,0),5.,2.,.3,1.)
		check(not hit.is_empty() and hit.particles>0 and hit.visual_only,"intentional hard-rock impact flecks preserved")
		p.emitting=true;fx.dust_contact_frames=4;fx.stop()
		check(not p.emitting and fx.rolling_dust_snapshot().contact_frames==4 and fx.rolling_dust_snapshot().solid_clumps==0,"stop retains contact telemetry but ends emission")
		fx.reset_run();check(not p.emitting and fx.dust_contact_frames==0,"run reset clears emission and telemetry")
		fx.queue_free();await process_frame
	print("ROLLING DUST RESOURCE QA ",assertions," assertions, ",failures," failures")
	quit(0 if failures==0 else 1)
