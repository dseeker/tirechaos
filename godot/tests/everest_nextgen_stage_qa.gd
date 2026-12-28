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
	var valley_visits:=0
	var failed_valley_visits:=0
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
		var valley_events_before:int=int(game.event_counts.get("valley_milestone",0))
		var valley_witness:Dictionary={}
		check(game.launch(30.0,aim) and game.power==10.0,"actual earned tractor launch bracket caps requested power at 10 m/s")
		for tick in 60000:
			await physics_frame
			if tick==300:game.director.cycle_camera()
			if tick==600:game.director.cycle_camera()
			if game.director.formation_enabled:observed_manual_drone=true
			if game.valley_seen and valley_witness.is_empty():
				valley_witness={"state":game.state,"speed_mps":game.tire.linear_velocity.length(),"path_m":game.path_length,"elapsed":game.elapsed}
			if game.state!="RUNNING":break
		var end:Vector3=game.tire.position
		var d:Dictionary=game.director.telemetry()
		var drop:float=game.world.summit_position().y-end.y
		max_drop=maxf(max_drop,drop);max_path=maxf(max_path,game.path_length)
		var valley_event_delta:int=int(game.event_counts.get("valley_milestone",0))-valley_events_before
		check(valley_event_delta==int(game.valley_seen),"actual per-attempt valley milestone event agrees with current attempt state")
		if game.valley_seen:
			valley_visits+=1
			if game.state=="OFF MAP":
				failed_valley_visits+=1
				# A prior failed launch can legitimately cross the optional
				# valley milestone. Observe that it remained RUNNING with
				# actual motion and travelled farther before leaving the map.
				check(not valley_witness.is_empty() and valley_witness.get("state","")== "RUNNING" and float(valley_witness.get("speed_mps",0.0))>.18 and game.path_length>float(valley_witness.get("path_m",INF)) and game.elapsed>float(valley_witness.get("elapsed",INF)) and game.world.outside_map(end),"actual prior valley crossing continues moving and can still fail off map")
				check(not bool(game.stage_result.get("passed",false)) and int(game.stage_result.get("stars",-1))==0 and profile.clean_stars[5]==0 and game.stage_result.get("tires",[true]).is_empty() and game.stage_result.get("abilities",[true]).is_empty() and not bool(game.stage_result.get("mastery_unlocked",true)) and game.stage_result.get("liveries",[true]).is_empty(),"actual off-map valley attempt gives no stage clear or unlock")
		real_hits=game.physical_hits;real_releases=game.snow_releases
		camera_frames=game.camera_samples;framed_frames=game.framed_samples
		print("NEXTGEN NATURAL ",JSON.stringify({"heading":aim,"state":game.state,"end":[end.x,end.y,end.z],"drop_m":drop,"path_m":game.path_length,"score":game.stage_score,"valley_seen":game.valley_seen,"valley_event_delta":valley_event_delta,"valley_witness":valley_witness,"rest":game.run_rest.snapshot(),"real_distinct_hits":game.hit_ids.size(),"snow_releases":game.snow_releases,"snow_peak_bodies":game.snow_peak_bodies,"camera_frames":game.camera_samples,"framed":game.framed_samples,"min_camera_clearance":game.minimum_camera_clearance,"active_terrain_tiles":game.world.fine.size(),"active_targets_peak":game.targets.peak_live,"telemetry":d}))
		check(end.is_finite() and game.state!="RUNNING" and game.top_speed>10.0,"actual untampered earned tire gravity descent terminates")
		if bool(game.stage_result.get("passed",false)):break
	check(max_drop>1000.0 and max_path>1500.0,"earned tire travels genuine kilometer-scale natural terrain")
	check(observed_manual_drone,"manual formation camera selected during real descent and returned")
	check(real_hits>0 and game.hit_ids.size()==real_hits,"at least one genuine unique solver-hit target, no repeated contact inflation")
	check(real_releases>0 and game.snow_peak_bodies<=64,"actual terrain contact triggers real bounded snow release")
	check(camera_frames>0 and framed_frames>=camera_frames*.95 and game.minimum_camera_clearance>=0.15,"director tracks true physical tire across natural descent")
	check(game.world.max_resident<=14,"terrain stream remains bounded while actual snow fronts move")
	var hit_events:=0
	var score_from_events:=0
	for ev in game.score_events:
		if ev.event=="physical_target_hit":
			if float(ev.data.normal_impulse_ns)>0.0:hit_events+=1
			score_from_events+=int(ev.data.base_points)
		if ev.event=="ledger_reward":score_from_events+=int(ev.data.points)
	check(hit_events==real_hits and score_from_events==game.stage_score,"actual collision and ledger rewards exactly conserve score")
	check(bool(game.stage_result.get("passed",false)) and profile.clean_stars[5]>0 and game.hit_ids.size()>=8 and game.stage_score>=4000 and game.state=="RUN COMPLETE","real normal-rest result clears only after earned hit and score gate")
	# Require the successful ordinary attempt itself to settle without
	# visiting the optional valley, independent of any previous failed
	# attempts. This is measured true physical rest, not an easier gate.
	var settled:Dictionary=game.run_rest.snapshot()
	check(game.state=="RUN COMPLETE" and not game.valley_seen and not game.world.outside_map(game.tire.position) and game.tire.freeze and float(settled.rest_seconds)>=2.0 and (settled.supported or settled.sleeping) and float(settled.linear_mps)<=.18 and float(settled.rim_mps)<=.18 and float(settled.rest_drift_m)<=.08 and game.tire.linear_velocity.length()<=.18 and game.tire.angular_velocity.length()*game.radius<=.18,"ordinary resting finish legitimately clears without forcing valley distance")
	check(profile.clean_stars[5]==2,"resting clear grants earned silver, valley is optional third-star objective")
	print("NEXTGEN RESULT valley_visits=",valley_visits," failed_valley_visits=",failed_valley_visits," successful_valley_seen=",game.valley_seen," hits=",real_hits," snow=",real_releases," camera ",framed_frames,"/",camera_frames," score=",game.stage_score," result=",game.stage_result)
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
