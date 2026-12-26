extends SceneTree
## Actual game terminal events, no direct _finish calls or fake score/events.
## Default local fixture stages a real supported rest and physical moving
## map-boundary crossing in whichever actual map is selected by command flags.
## Optional --terminal-natural makes a normal player release from the start.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func wait_results(g:Node3D,limit:int)->void:
	for i in limit:
		if g.state=="RESULTS":break
		await physics_frame
func wait_ready(g:Node3D,score:int,run:int)->void:
	for i in 430:
		if g.state=="READY":break
		await physics_frame
	check(g.state=="READY" and g.tire.freeze and g.stage_score==score and g.run_id==run,"actual timed auto-return READY with preserved score and run, no relaunch")
func run()->void:
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(5)
	g.slow_enabled=false
	var caldera:bool="--terminal-caldera" in OS.get_cmdline_user_args()
	if caldera:
		# Eligibility fixture only; physical terminal outcome still from Jolt.
		for i in 3:g.career.progress.clean_stars[i]=2
		check(g._career_set_stage(3,CareerProgress.Mode.CAREER),"actual eligible Caldera stage selected")
		await ticks(4)
	var w:MountainWorld=g.world
	var bounds:Array=w.physical_bounds();var regional:=w.regional_profile!=null
	check(regional==(caldera or "--irish-scale" in OS.get_cmdline_user_args()),"actual requested physical map profile selected")
	check(w.map_boundary_policy()==("regional_local_floor" if caldera else ("regional_absolute_floor" if regional else "legacy_local_floor")),"actual correct compact/Irish/Caldera vertical floor policy")
	print("TERMINAL ACTIVE MAP ",JSON.stringify({"physical_bounds":bounds,"regional_map":regional,"map_boundary_policy":w.map_boundary_policy(),"biome":g.biome,"natural":"--terminal-natural" in OS.get_cmdline_user_args()}))
	if "--terminal-natural" in OS.get_cmdline_user_args():
		# Same ordinary release control as browser smoke; regional option uses
		# max legal power, not a velocity injection or custom path.
		if regional:g.power_slider.value=g.power_slider.max_value
		g.aim_slider.value=0.0;g.launch();check(g.state=="RUNNING","actual legal natural player launch")
		await wait_results(g,60000)
		check(g.state=="RESULTS" and g.time>1 and g.total_path>4,"actual natural gameplay reaches a physical result")
		if g.state!="RESULTS":quit(1);return
		print("TERMINAL NATURAL ",JSON.stringify({"path_m":g.total_path,"distance_m":g.distance,"score":g.stage_score,"hits":g.career_hits.hits.size(),"failed":g.run_failed,"position":LabTrace.vec(g.tire.global_position),"motion":g.run_rest.snapshot()}))
		var score:int=g.stage_score;var run_id:int=g.run_id
		check(g.auto_return_remaining>=2.8 and g.auto_return_remaining<=3.0,"actual physical result starts three-second countdown")
		await wait_ready(g,score,run_id)
		print("TERMINAL QA checks=",checks," failures=",failures)
		quit(1 if failures>0 else 0);return
	# Actual current map dimensions choose all fixture sites, no compact-map
	# location assumptions. A real rigid body settles on physical flat support.
	var x:float=clampf(MountainWorld.START+22.0,float(bounds[0])+20.0,float(bounds[1])-20.0)
	var z:float=clampf(50.0,float(bounds[2])+20.0,float(bounds[3])-20.0)
	if caldera:
		x=clampf(200.0,float(bounds[0])+20.0,float(bounds[1])-20.0)
		for candidate in [100.0,140.0,180.0,220.0,260.0]:
			if w.surface_kind(x,candidate)!="LAVA":z=candidate;break
	var r:float=g.effective_spec().radius
	g.launch();await ticks(2)
	var pad:=StaticBody3D.new();pad.collision_layer=1;pad.collision_mask=4
	var shape:=BoxShape3D.new();shape.size=Vector3(8,.4,8)
	var collision:=CollisionShape3D.new();collision.shape=shape;pad.add_child(collision);w.add_child(pad)
	pad.global_position=Vector3(x,w.height(x,z)+5.0,z)
	var pos:=pad.global_position+Vector3.UP*(.2+r+.06)
	w.sync_region(pos)
	g.tire.global_position=pos;g.tire.rotation=Vector3.ZERO;g.tire.linear_velocity=Vector3(.06,0,0);g.tire.angular_velocity=Vector3.ZERO;g.tire.sleeping=false
	g.last_position=pos;g.last_x=pos.x
	await wait_results(g,1200)
	var rest:Dictionary=g.run_rest.snapshot()
	check(g.state=="RESULTS" and not g.run_failed and g.tire.freeze and rest.rest_seconds>=2.0 and (rest.supported or rest.sleeping),"actual Jolt support and physical rest ends normal run")
	if g.state!="RESULTS":quit(1);return
	check(not w.outside_map(g.tire.global_position) and g.auto_return_remaining>=2.8,"actual rest remains inside selected domain before countdown")
	var score:int=g.stage_score;var run_id:int=g.run_id
	await wait_ready(g,score,run_id)
	pad.queue_free();await ticks(3)
	# Actual moving tire begins inside the true active +Z edge. Jolt motion
	# crosses it and the original _physics_process detects and terminates.
	g.launch();await ticks(2)
	var edge:=Vector3(x,w.surface_fx_height(x,float(bounds[3])-.25)+r+.07,float(bounds[3])-.25)
	w.sync_region(edge,Vector3(0,0,12.0));g.tire.global_position=edge;g.tire.linear_velocity=Vector3(0,0,12.0);g.tire.angular_velocity=Vector3(12.0/r,0,0);g.tire.sleeping=false
	g.last_position=edge;g.last_x=edge.x
	check(not w.outside_map(edge),"moving fixture starts inside the actual physical domain")
	await wait_results(g,120)
	check(g.state=="RESULTS" and g.run_failed and not g.career.last_result.passed and g.tire.freeze,"actual moving boundary exit fails, rather than a false physical rest/clear")
	if g.state!="RESULTS":quit(1);return
	check(w.outside_map(g.tire.global_position) and g.auto_return_remaining>=2.8,"actual moving exit is outside selected map before countdown")
	# A staged radial boundary approach can trigger a real geographic
	# milestone before it crosses. The trace validator independently checks
	# terminal bonus=0; auto-return preserves the actual final score, not
	# the pre-launch score (which legitimately can change before exit).
	var exit_score:int=g.stage_score
	await wait_ready(g,exit_score,g.run_id)
	print("TERMINAL QA checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
