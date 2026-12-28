extends SceneTree
const EarthTrack=preload("res://scripts/earth_contact_track.gd")
var game:Node3D
var failures:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func witness(label:String)->void:
	var tire:TireDeformableBody=game.tire
	var rows:Array=[]
	for m in tire.surface_manifolds:
		if m.collider==game.world.surface:
			rows.append({"point":LabTrace.vec(m.point),"impulse":m.impulse,"slip":m.slip,"dt":m.dt,"velocity":LabTrace.vec(m.velocity)})
	print("PHYSICAL ",label," ",JSON.stringify({"position":LabTrace.vec(tire.position),"linear":LabTrace.vec(tire.linear_velocity),"angular":LabTrace.vec(tire.angular_velocity),"score":game.stage_score,"legacy_count":game.world.trail.run_count,"legacy_peak":game.world.trail.run_peak,"solver_tick":tire.fitting_contact_tick,"manifolds":rows}))
	if is_instance_valid(game.world.trail.earth_track):print("EARTH ",label," ",JSON.stringify(game.world.trail.earth_track.snapshot()))
func run()->void:
	for k in range(24):check(EarthTrack.mapped_soil(k)==(k in [20,21]),"named source class %d exact eligibility"%k)
	check(EarthTrack.profile(0,.1)==0 and EarthTrack.profile(.5,.1)==0 and EarthTrack.profile(1,.1)==0 and EarthTrack.profile(.875,.1)>.09,"optical-only berm source profile")
	game=load("res://scenes/descent.tscn").instantiate();root.add_child(game)
	game.practice_mode=true;await ticks(4);game.slow_enabled=false
	check(game.biome==0,"actual authored Irish stage")
	var world:MountainWorld=game.world
	var site:=Vector2(INF,INF)
	for x in range(12,80,2):
		for z in range(-43,44,2):
			if EarthTrack.eligible(world,Vector3(x,world.surface_fx_height(x,z),z)) and EarthTrack.eligible(world,Vector3(x+1.5,world.surface_fx_height(x+1.5,z),z)) and world.normal_at(x,z).y>.86:
				site=Vector2(x,z);break
		if site.is_finite():break
	check(site.is_finite(),"actual eligible earthen roll site")
	if not site.is_finite():quit(1);return
	game._select_tire(1);game.launch();await ticks(2)
	var spec:Dictionary=game.effective_spec()
	game.tire.global_position=Vector3(site.x,CareerLaunchProfile.seated_y(world,site.x,site.y,spec,0),site.y)
	game.tire.rotation=Vector3.ZERO
	game.tire.linear_velocity=Vector3.RIGHT.slide(world.normal_at(site.x,site.y)).normalized()*8
	game.tire.angular_velocity=Vector3(0,0,-CareerLaunchProfile.launch_spin(8,spec.radius))
	for i in 100:
		await physics_frame
		witness("roll-%03d"%i)
		if game.state!="RUNNING":break
	var enabled:=WorldPreviewProfile.enabled("--solver-earth-track")
	var fx:Node3D=world.trail.earth_track
	check(is_instance_valid(fx)==enabled,"optional runtime binding and explicit negative")
	if enabled:
		check(fx.contacts>5 and fx.stamps>0 and fx.max_pressure>0.0,"actual measured earthen contact creates nonzero stamps")
		check(float(fx.last.center_delta_m)>.02 and fx.max_berm>0,"actual contact location differs from wheel center and optical berm nonzero")
	var before:int=fx.contacts if enabled else 0
	game.tire.global_position+=Vector3.UP*5
	game.tire.linear_velocity=Vector3(2,0,0)
	# One solver tick can carry previous contact; record actual air after two.
	await ticks(2);var air_before:int=fx.contacts if enabled else 0
	for i in 8:
		await physics_frame;witness("air-%03d"%i)
	if enabled:check(fx.contacts==air_before and fx.contacts>=before,"airborne interval contributes no earth contact")
	check(world.trail.run_count>0,"legacy track gameplay counters retained")
	print("EARTH CONTACT QA ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
