extends SceneTree
## Named source ROI local-release QA, not ordinary career launch or screenshot.
## Real map terrain and Jolt contact; no injected force, impulse or score.
const EarthTrack=preload("res://scripts/earth_contact_track.gd")
var game:Node3D
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	game=load("res://scenes/descent.tscn").instantiate();root.add_child(game)
	game.practice_mode=true;await ticks(4);game.slow_enabled=false
	var world:MountainWorld=game.world
	check(world.regional_profile is IrishMappedTerrain,"actual named Irish source terrain enters from game")
	if not world.regional_profile is IrishMappedTerrain:quit(1);return
	var source:=world.regional_profile as IrishMappedTerrain
	# Actual nearest broad valid source class21 patch, selected by independent
	# 5x5 source-class neighborhood scan. No change to source or collider.
	var site:=Vector2(-215,629)
	var classes_ok:=true
	for dx in range(-2,3):
		for dz in range(-2,3):classes_ok=classes_ok and source.class_at(site+Vector2(dx,dz)*2)==21
	check(classes_ok,"25 contiguous actual source bare/disturbed cells surrounding ROI")
	game._select_tire(1);game.launch();await ticks(2)
	var spec:Dictionary=game.effective_spec()
	var p:=Vector3(site.x,CareerLaunchProfile.seated_y(world,site.x,site.y,spec,0)+.65,site.y)
	var n:=world.normal_at(p.x,p.z)
	var v:=Vector3.RIGHT.slide(n).normalized()*12.0-n*5.0
	world.sync_region(p,v)
	game.tire.global_position=p;game.last_position=p;game.last_x=p.x
	game.tire.rotation=Vector3.ZERO;game.tire.linear_velocity=v;game.tire.angular_velocity=Vector3.ZERO
	world.trail.reset_run()
	var actual_count:=0;var actual_soil:=0;var peak_slip:=0.0;var peak_j:=0.0;var peak_speed:=0.0
	var fx:Node3D=world.trail.earth_track
	for i in 100:
		await physics_frame
		var tire:TireDeformableBody=game.tire
		var rows:Array=[]
		for m in tire.surface_manifolds:
			if m.collider!=world.surface:continue
			var cls:=source.class_at(Vector2(m.point.x,m.point.z))
			actual_count+=1
			if cls in [20,21]:
				actual_soil+=1;peak_slip=maxf(peak_slip,float(m.slip));peak_j=maxf(peak_j,float(m.impulse));peak_speed=maxf(peak_speed,Vector3(m.velocity).length())
			rows.append({"class":cls,"point":LabTrace.vec(m.point),"impulse":m.impulse,"slip":m.slip,"dt":m.dt,"velocity":LabTrace.vec(m.velocity)})
		print("PHYSICAL ",i," ",JSON.stringify({"position":LabTrace.vec(tire.position),"linear":LabTrace.vec(tire.linear_velocity),"angular":LabTrace.vec(tire.angular_velocity),"score":game.stage_score,"legacy_count":world.trail.run_count,"legacy_peak":world.trail.run_peak,"solver_tick":tire.fitting_contact_tick,"manifolds":rows}))
		if is_instance_valid(world.trail.earth_track):fx=world.trail.earth_track;print("EARTH ",i," ",JSON.stringify(fx.snapshot()))
		if game.state!="RUNNING":break
	print("MAPPED WITNESS ",JSON.stringify({"actual_ground_manifolds":actual_count,"actual_soil_manifolds":actual_soil,"peak_actual_slip_mps":peak_slip,"peak_actual_impulse_ns":peak_j,"peak_actual_speed_mps":peak_speed,"fine_peak":world.regional_stream.peak_fine,"site":[site.x,site.y]}))
	check(actual_soil>5 and peak_slip>2.0 and peak_j>0.0,"actual high-slip named source soil solver contacts")
	var enabled:=WorldPreviewProfile.enabled("--solver-earth-track")
	check(is_instance_valid(fx)==enabled,"optional source candidate runtime binding")
	if enabled:
		check(fx.contacts>3 and fx.stamps>0 and fx.max_slip>2.0,"candidate captures actual source high slip with coherent optical stamps")
		check(fx.max_berm>0 and fx.snapshot().collision_displacement_m==0,"optical-only berm; no collision change")
	check(world.regional_stream.peak_fine<=10,"existing native collision residency bounded")
	print("MAPPED EARTH ROI QA ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
