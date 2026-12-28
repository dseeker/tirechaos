extends SceneTree
# Actual mapped stage and ordinary controller, explicit prior grass QA result
# inspection plus genuine physical out-of-map result. No fake solver contacts.
var g:Node3D
var count:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	count+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap()->Dictionary:
	return {"position":LabTrace.vec(g.tire.global_position),"linear":LabTrace.vec(g.tire.linear_velocity),"angular":LabTrace.vec(g.tire.angular_velocity),"score":g.stage_score,"state":g.state,"camera":LabTrace.vec(g.camera.global_position),"basis_x":LabTrace.vec(g.camera.global_basis.x),"basis_y":LabTrace.vec(g.camera.global_basis.y),"basis_z":LabTrace.vec(g.camera.global_basis.z),"last_forward":LabTrace.vec(g.camera.last_forward),"shot":g.camera.shot}
func hold(label:String)->void:
	var rows:Array=[];var start_pos:Vector3=g.tire.global_position;var start_vel:Vector3=g.tire.linear_velocity;var score:int=g.stage_score
	var finite:=true;var direction_valid:=true;var min_cross:=INF;var near_nonzero:=0;var min_ground:=INF
	for i in 2040:
		await physics_frame
		var goal:=Vector3(g.tire.linear_velocity.x,0,g.tire.linear_velocity.z).normalized()
		var delta:float=g.camera.last_forward.cross(goal).length_squared()
		if delta>0.:
			min_cross=minf(min_cross,delta)
			if delta<1.e-12:near_nonzero+=1
		finite=finite and g.camera.global_position.is_finite() and g.camera.global_basis.is_finite()
		direction_valid=direction_valid and g.camera.last_forward.is_finite() and absf(g.camera.last_forward.length()-1.)<.001
		min_ground=minf(min_ground,g.camera.global_position.y-g.world.height(g.camera.global_position.x,g.camera.global_position.z))
		if i<10 or i%120==0 or i==2039:rows.append(snap())
	check(g.state=="RESULTS" and g.tire.freeze and start_vel.length()>1.0,"actual nonzero stored result velocity and 17-second result state")
	check(g.tire.global_position==start_pos and g.tire.linear_velocity==start_vel and g.stage_score==score,"result frozen physical body and score unchanged throughout")
	check(finite and direction_valid and min_ground>.15,"actual camera transform/dir finite and terrain clear during long result")
	print("PARALLEL_HOLD ",JSON.stringify({"label":label,"samples":rows,"actual_hold_ticks":2040,"min_nonzero_cross_sq":min_cross if is_finite(min_cross) else -1.,"near_nonzero_samples":near_nonzero,"ground_clearance_min":min_ground,"start_velocity":LabTrace.vec(start_vel)}))
func run()->void:
	g=load("res://scenes/descent.tscn").instantiate();root.add_child(g);g.practice_mode=true;await ticks(4);g.slow_enabled=false
	var world:MountainWorld=g.world;var source:=world.regional_profile as IrishMappedTerrain
	check(is_instance_valid(source),"actual mapped terrain")
	if source==null:quit(1);return
	var site:=Vector2(-13,-1);check(source.class_at(site)==1,"actual grass ROI from prior real diagnostic")
	g._select_tire(1);g.launch();await ticks(2)
	var spec:Dictionary=g.effective_spec();var n:=world.normal_at(site.x,site.y)
	var p:=Vector3(site.x,CareerLaunchProfile.seated_y(world,site.x,site.y,spec,0)+.35,site.y)
	var v:=Vector3.RIGHT.slide(n).normalized()*9.0-n*3.0
	g.tire.global_position=p;g.last_position=p;g.last_x=p.x;g.tire.rotation=Vector3.ZERO;g.tire.linear_velocity=v;g.tire.angular_velocity=Vector3.ZERO
	world.sync_region(p,v);world.trail.reset_run()
	var ordinary:Array=[];var contacts:=0
	for i in 100:
		await physics_frame
		ordinary.append(snap())
		for m in g.tire.surface_manifolds:
			if m.collider==world.surface and float(m.impulse)>0.0:contacts+=1
	check(contacts>0 and g.state=="RUNNING","actual ordinary physical contacts before diagnostic result")
	print("PARALLEL_ORDINARY ",JSON.stringify(ordinary))
	# Exact prior agent's staged result-state inspection (not claiming earned
	# rest): actual stage code freezes a real currently-moving tire.
	g.tire.global_position+=Vector3.UP*5.;g.last_position=g.tire.global_position;g.tire.linear_velocity=Vector3(2,0,0);await ticks(11)
	g._toggle_pause();await ticks(20);g._toggle_pause()
	if g.state=="RUNNING":g._finish("RUN COMPLETE")
	g._cancel_auto_return("staged diagnostic result inspection")
	await hold("prior_explicit_result")
	# Separate genuine out-of-map result: actual ordinary launch turns camera
	# with the rolling subject, then developer stages a mid-run airborne
	# approach from inside physical map. Actual user runtime exits naturally.
	g.prepare();g.aim_slider.value=45.;g.power_slider.value=5.;g.slow_enabled=false;g.launch();await ticks(30)
	var bounds:Array=world.physical_bounds()
	var edge:=Vector3(float(bounds[1])-.22,0.,0.)
	edge.y=world.height(edge.x,edge.z)+5.
	check(not world.outside_map(edge),"actual staged start inside authoritative boundary")
	world.sync_region(edge,Vector3(2,0,0));g.tire.global_position=edge;g.tire.linear_velocity=Vector3(2,0,0);g.tire.angular_velocity=Vector3.ZERO;g.last_position=edge;g.last_x=edge.x
	for i in 80:
		await physics_frame
		if g.state=="RESULTS":break
	check(g.state=="RESULTS" and world.outside_map(g.tire.global_position) and g.run_failed,"natural actual out-of-map terminal reached from inside")
	g._cancel_auto_return("legitimate result inspection")
	await hold("actual_out_of_map")
	if g.camera.has_method("smooth_normal_ground_heading"):
		# Additional pure ordinary cases ensure the fix does not reroute
		# any existing general slerp branch or actual impact handoff.
		var same:=true
		for heading:float in [-170.,-90.,-30.,30.,90.,170.]:
			var a:=Vector3.RIGHT;var ang:=deg_to_rad(heading);var b:=Vector3(cos(ang),0,sin(ang))
			for weight:float in [.03,.2,.6,.9]:same=same and g.camera.smooth_normal_ground_heading(a,b,weight)==a.slerp(b,weight).normalized()
		check(same,"ordinary ground-heading slerp remains bit-identical")
	print("NORMAL CAMERA PARALLEL QA ",count," checks, ",failed," failures")
	quit(int(failed>0))
