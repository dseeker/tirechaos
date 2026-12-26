extends SceneTree
## Actual full normal game benchmark, not a render FPS test. Run each case
## in its own isolated XDG data dir and trace. Test horizon never terminates
## game as a successful result: bounded incomplete run is reported/fails.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+label)
func stats(values:PackedFloat64Array)->Dictionary:
	if values.is_empty():return {"samples":0}
	var sorted:=values.duplicate()
	sorted.sort()
	var total:=0.
	for value in sorted:total+=value
	var n:=sorted.size()
	return {"samples":n,"mean_us":total/n,"p50_us":sorted[mini(n-1,ceili(n*.50)-1)],"p95_us":sorted[mini(n-1,ceili(n*.95)-1)],"p99_us":sorted[mini(n-1,ceili(n*.99)-1)],"max_us":sorted[n-1]}
func rest_observations(g:AvalancheGame)->Dictionary:
	# Bounded diagnostic readback only, no physics writes and no extra
	# queries at game tick frequency. Include witness state for actual
	# blockers at the test horizon; never infer finished from a sample.
	var awake:=0
	var rows:Array[Dictionary]=[]
	var eligible:=0
	var supported:=0
	for body in g.active+g.targets+g.fragments:
		if body.sleeping or body.freeze or not body.visible:continue
		awake+=1
		var witness= g.rest_witnesses.get(body)
		if witness!=null:
			eligible+=1
			if witness.supported:supported+=1
		if rows.size()>=12:continue
		var row:Dictionary={"name":str(body.name),"position":[body.position.x,body.position.y,body.position.z],"linear_mps":body.linear_velocity.length(),"angular_radps":body.angular_velocity.length()}
		if witness!=null:
			row["supported"]=witness.supported
			row["duration"]=witness.duration
			row["max_drift_m"]=witness.max_drift
			row["max_rotation_rad"]=witness.max_rotation
		rows.append(row)
	return {"awake":awake,"eligible_witness":eligible,"supported":supported,"quiet_witnesses":g.supported_quiet_bodies,"global_idle_s":g.idle_time,"awake_samples":rows}

func run()->void:
	var region:=0
	var count:=100
	var tire_id:=""
	var max_seconds:=180.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--storm-map="):region=arg.trim_prefix("--storm-map=").to_int()
		elif arg.begins_with("--storm-count="):count=arg.trim_prefix("--storm-count=").to_int()
		elif arg.begins_with("--storm-tire="):tire_id=arg.trim_prefix("--storm-tire=")
		elif arg.begins_with("--storm-benchmark-horizon="):max_seconds=arg.trim_prefix("--storm-benchmark-horizon=").to_float()
	if region not in range(5) or count not in [100,300,500] or max_seconds<=0. or max_seconds>600.:
		print("FAIL invalid benchmark scenario");quit(2);return
	var g:AvalancheGame=load("res://scenes/avalanche.tscn").instantiate()
	root.add_child(g)
	for i in 3:await physics_frame
	check(g.select_map(region),"normal actual game map selection")
	for i in 3:await physics_frame
	check(g.tire_selection.selected_id.is_empty() if tire_id.is_empty() else g.select_storm_tire(tire_id),"actual class selection (normal earned or explicit DEV)")
	g.tire_count=count;g.pattern=1
	check(count<=g.storm_capacity() and g.begin(),"normal actual full DUMP release fits selected geometry")
	if bad>0:quit(2);return
	var script_us:=PackedFloat64Array()
	var engine_us:=PackedFloat64Array()
	var wall_us:=PackedFloat64Array()
	var peak_pairs:=0
	var peak_active:=0
	var peak_islands:=0
	var peak_memory:=0
	var peak_nodes:=0
	var last_tick:=0
	var last_cost:=0
	var last_clock:=Time.get_ticks_usec()
	var start:=last_clock
	var first_class_mass_checked:=false
	var last_progress:=-1
	var max_ticks:=ceili(max_seconds*120.)+720
	for tick in max_ticks:
		await physics_frame
		var clock:=Time.get_ticks_usec()
		var measured:int=g.measured_ticks
		if measured>last_tick:
			var n:=measured-last_tick
			script_us.append(float(g.step_usec_total-last_cost)/n)
			engine_us.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1e6)
			wall_us.append(float(clock-last_clock)/n)
			last_tick=measured;last_cost=g.step_usec_total
			if measured%12==0:
				peak_pairs=maxi(peak_pairs,int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)))
				peak_active=maxi(peak_active,int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)))
				peak_islands=maxi(peak_islands,int(Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT)))
				peak_memory=maxi(peak_memory,int(Performance.get_monitor(Performance.MEMORY_STATIC)))
				peak_nodes=maxi(peak_nodes,int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
			if not first_class_mass_checked and g.active.size()>0 and not tire_id.is_empty():
				var spec:=g.tire_selection.spec()
				var body:=g.active[0]
				var cylinder:CylinderShape3D=body.get_child(0).shape
				var state:=PhysicsServer3D.body_get_direct_state(body.get_rid())
				first_class_mass_checked=state!=null and absf(1./state.inverse_mass-float(spec.mass))<maxf(.001,float(spec.mass)*.0001) and is_equal_approx(cylinder.radius,float(spec.radius)) and is_equal_approx(cylinder.height,float(spec.width)) and body.inertia.distance_to(g.tire_selection.inertia())<maxf(.001,g.tire_selection.inertia().length()*.0001)
			var progress:=floori(g.elapsed/10.)
			if progress>last_progress:
				last_progress=progress
				print("BENCH LIVE "+JSON.stringify({"seconds":g.elapsed,"released":g.released,"moving":g.stopped_at_motion,"hits":g.hits,"furthest_x":g.furthest_x,"active":g.active.size(),"engine_physics_us":engine_us[-1],"script_us":script_us[-1],"rest":rest_observations(g)}))
		last_clock=clock
		if g.phase=="RESULTS" or g.elapsed>=max_seconds:break
	var natural:=g.phase=="RESULTS"
	var result:Dictionary=g.result.duplicate(true) if natural else {"released":g.released,"hits":g.hits,"score_so_far":g.score_base,"seconds":g.elapsed,"motion":g.stopped_at_motion,"furthest_x":g.furthest_x,"finish_reason":"BENCHMARK HORIZON (not game result)"}
	var summary:Dictionary={"map":region,"tire_id":tire_id,"count":count,"summit":g.summit_active(),"legacy_height":StormRegion.Summit.legacy_queries(),"renderer":RenderingServer.get_current_rendering_method(),"headless":DisplayServer.get_name()=="headless","simulation_hz":Engine.physics_ticks_per_second,"natural_terminal":natural,"result":result,"script_tick":stats(script_us),"engine_physics_tick":stats(engine_us),"wall_tick":stats(wall_us),"sampled_peak_collision_pairs":peak_pairs,"sampled_peak_active_physics":peak_active,"sampled_peak_islands":peak_islands,"sampled_peak_engine_static_memory_bytes":peak_memory,"sampled_peak_nodes":peak_nodes,"wall_observation_s":(Time.get_ticks_usec()-start)/1e6,"class_solver_readback":first_class_mass_checked,"supported_rest_enabled":g.supported_rest_enabled,"rest_at_observation_end":rest_observations(g)}
	print("STORM BENCHMARK "+JSON.stringify(summary))
	check(natural,"genuine natural terminal before benchmark horizon (never forced stop)")
	if natural:
		check(result.motion_at_finish==0 and result.finish_reason in ["SETTLED","OUT OF MAP"],"actual physical quiet/out-of-map result")
		check(result.released==count and result.peak_active<=count,"all chosen real pool bodies released within count")
		check(result.hits>0 and result.hits<=result.objects and result.score>0,"natural real unique impacts and score")
		if not tire_id.is_empty():
			check(first_class_mass_checked,"selected actual Jolt carcass dimensions and mass")
			if g._storm_recordless():
				check(not result.record_saved and not FileAccess.file_exists(g._record_path(region,count)),"DEV selected run terminal remains recordless")
			else:
				var record:=g.local_record()
				var class_path:=g._record_path(region,count)
				var base_path:=class_path.replace("-tire-"+tire_id+".json",".json")
				check(result.record_saved and record.get("last_result",{}).get("score",-1)==result.score and record.get("tire_id","")==tire_id and ("-tire-"+tire_id+".json") in class_path and not FileAccess.file_exists(base_path),"actual terminal earned class record written/read under distinct namespace, legacy untouched")
		if g.summit_active():
			check(result.section_arrivals[0]>0 and result.section_arrivals[1]>0 and result.section_arrivals[2]>0,"all three actual impact sections reached")
			check(result.seconds>40. and result.first_hit_s>20.,"long meaningful unassisted summit")
	check(Engine.time_scale==1.0 and g.camera_view==0,"normal simulation and unchanged selected camera")
	print("STORM BENCHMARK QA %d assertions, %d failures"%[checks,bad])
	quit(0 if bad==0 else 2)
