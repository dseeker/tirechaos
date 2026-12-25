extends SceneTree
## Isolated prior-stage profile fixture, never writes user progress. Natural
## launches use actual earned tire specs/brackets and no body teleporting.
var tests:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func frames(n:int)->void:
	for i in n:await physics_frame
func fixture_profile()->CareerProgress:
	var p:=CareerProgress.new()
	# Explicit simulated prior history only, in this headless fixture's RAM.
	# Actual Stage6 attempt must use the shared career token and real ledger.
	for i in range(5):
		p.clean_stars[i]=2
		p.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	p.selected_tire="tractor"
	return p
func run()->void:
	var game=load("res://scenes/everest_nextgen_stage.tscn").instantiate()
	root.add_child(game)
	await frames(3)
	check(game.state=="LOCKED" and not game.launch(10.0,90.0),"fresh profile cannot enter or fake Stage 6")
	check(game.ledger!=null,"shared hit-gated career ledger available")
	if game.ledger==null:quit(1);return
	var profile:=fixture_profile()
	game.use_profile(profile,CareerProgress.Mode.CAREER,true)
	await frames(3)
	check(game.state=="READY" and game.selected_tire_id=="tractor","valid prior-five-clears fixture can select earned tractor")
	check(not game.choose_tire("ultra_mining_truck") and not game.choose_tire("monster_truck"),"locked legendary and Monster cannot be used before earned gates")
	check(is_equal_approx(game.tire.mass,105.23) and absf(game.radius-.7025)<.001 and game.tire.inertia.is_equal_approx(CareerRuntime.ring_inertia(game.spec)),"actual earned tractor mass radius and annular inertia")
	check(game.targets.source_count>500 and game.targets.peak_live<100,"authored sparse terrain fields with bounded active target residency")
	var finishes:=0
	var observed_manual_drone:=false
	var real_hits:=0
	var real_releases:=0
	var camera_frames:=0
	var framed_frames:=0
	var max_drop:=0.0
	var max_path:=0.0
	for aim in [90.0,120.0,180.0]:
		if game.state!="READY":
			if not game.retry():break
			await frames(3)
		check(game.launch(30.0,aim) and game.power==10.0,"actual earned tractor launch bracket caps requested power at 10 m/s")
		for tick in 28800:
			await physics_frame
			if tick==300:game.director.cycle_camera()
			if tick==600:game.director.cycle_camera()
			if game.director.formation_enabled:observed_manual_drone=true
			if game.state!="RUNNING":break
		var end:Vector3=game.tire.position
		var d:Dictionary=game.director.telemetry()
		var drop:float=game.world.summit_position().y-end.y
		max_drop=maxf(max_drop,drop);max_path=maxf(max_path,game.path_length)
		if game.state=="VALLEY REACHED":finishes+=1
		real_hits=game.physical_hits;real_releases=game.snow_releases
		camera_frames=game.camera_samples;framed_frames=game.framed_samples
		print("NEXTGEN NATURAL ",JSON.stringify({"heading":aim,"state":game.state,"end":[end.x,end.y,end.z],"drop_m":drop,"path_m":game.path_length,"score":game.stage_score,"real_distinct_hits":game.hit_ids.size(),"snow_releases":game.snow_releases,"snow_peak_bodies":game.snow_peak_bodies,"camera_frames":game.camera_samples,"framed":game.framed_samples,"min_camera_clearance":game.minimum_camera_clearance,"active_terrain_tiles":game.world.fine.size(),"active_targets_peak":game.targets.peak_live,"telemetry":d}))
		check(end.is_finite() and game.state!="RUNNING" and game.top_speed>10.0,"actual untampered earned tire gravity descent terminates")
		if not game.stage_result.is_empty():break
	check(max_drop>1000.0 and max_path>1500.0,"earned tire travels genuine kilometer-scale natural terrain")
	check(observed_manual_drone,"manual formation camera selected during real descent and returned")
	check(real_hits>0 and game.hit_ids.size()==real_hits,"at least one genuine unique solver-hit target, no repeated contact inflation")
	check(real_releases>0 and game.snow_peak_bodies<=64,"actual terrain contact triggers real bounded snow release")
	check(camera_frames>0 and framed_frames>=camera_frames*.95 and game.minimum_camera_clearance>=0.15,"director tracks true physical tire across natural descent")
	check(game.world.max_resident<=14,"terrain stream remains bounded while actual snow fronts move")
	var hit_events:=0
	var score_from_events:=0
	for ev in game.events:
		if ev.event=="physical_target_hit":
			if float(ev.data.normal_impulse_ns)>0.0:hit_events+=1
			score_from_events+=int(ev.data.base_points)
		if ev.event=="ledger_reward":score_from_events+=int(ev.data.points)
	check(hit_events==real_hits and score_from_events==game.stage_score,"actual collision and ledger rewards exactly conserve score")
	check(bool(game.stage_result.get("passed",false)) and profile.clean_stars[5]>0 and game.hit_ids.size()>=8 and game.stage_score>=4000 and game.state in ["RUN COMPLETE","VALLEY REACHED"],"real normal-rest or valley result clears only after earned hit and score gate")
	check(game.state=="RUN COMPLETE" and finishes==0,"ordinary resting finish legitimately clears without forcing valley distance")
	check(profile.clean_stars[5]==2,"resting clear grants earned silver, valley is optional third-star objective")
	print("NEXTGEN RESULT finishes=",finishes," hits=",real_hits," snow=",real_releases," camera ",framed_frames,"/",camera_frames," score=",game.stage_score," result=",game.stage_result)
	# Separate control fixture, explicitly not a natural route: real tire is
	# placed out of map to exercise fail/auto-ready/last-shot refill logic.
	# No contact or score injection. Prior natural exploration proves carry.
	var failed_profile:=fixture_profile()
	game.use_profile(failed_profile,CareerProgress.Mode.CAREER,true)
	await frames(3)
	game.shots_left=1
	check(game.launch(10.0,90.0),"controlled last-shot boundary probe launches actual earned tire")
	game.tire.position=Vector3(3842,game.tire.position.y,0)
	await frames(5)
	check(game.state=="OFF MAP" and not game.stage_result.get("passed",false) and failed_profile.clean_stars[5]==0,"actual out-of-bounds state cannot clear or award profile")
	await frames(370)
	check(game.state=="READY" and game.tire.freeze and game.shots_left==5 and game.ledger.call("snapshot").volleys==2,"three-second automatic READY and volley refill; no forced launch")
	print("EVEREST NEXTGEN STAGE QA %d assertions, %d failures"%[tests,failures])
	quit(failures)
