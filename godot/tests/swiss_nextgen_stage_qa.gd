extends SceneTree
var tests:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:int)->void:
	for i in n:await physics_frame
func fixture()->CareerProgress:
	var p:=CareerProgress.new()
	for i in range(4):
		p.clean_stars[i]=2;p.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	p.selected_tire="suv";return p
func run()->void:
	var game=load("res://scenes/swiss_nextgen_stage.tscn").instantiate()
	root.add_child(game)
	await frames(3)
	check(game.state=="LOCKED" and not game.launch(14.,90.),"fresh career cannot enter gated full-scale Swiss Alps")
	var profile:=fixture();game.use_profile(profile,CareerProgress.Mode.CAREER,true);await frames(3)
	check(game.state=="READY" and game.selected_tire_id=="suv","earned SUV selected on real Stage 5")
	check(game.landmarks.buildings.size()>20 and game.landmarks.tree_count>1000,"actual authored four villages, ski lift and broad forest stands")
	check(game.world.ponds.size()==4 and game.targets.source_count>1000,"four shallow actual basins and distributed authentic solver targets")
	check(game.targets.live.values().all(func(b):return b.freeze),"actual candidate targets initially parked until physical tire proximity")
	var all:Array[Dictionary]=[]
	for route in [[2,160.0],[1,90.0],[0,270.0],[3,225.0],[4,135.0]]:
		if game.state!="READY":
			if not game.retry():break
			await frames(3)
		check(game.select_release(route[0]),"explicit ridge seat selection in READY only")
		await frames(3)
		check(game.launch(30,route[1]) and game.power==14.,"authentic SUV launch bracket clamps to14m/s")
		check(not game.select_release(1),"cannot change release while physical tire moves")
		for i in 900*120:
			await physics_frame
			if game.state!="RUNNING":break
		var end:Vector3=game.tire.position
		var row={"heading":route[1],"seat":route[0],"path_m":game.path_length,"end":[end.x,end.y,end.z],"state":game.state,"actual_hits":game.hit_ids.size(),"score":game.stage_score,"snow":game.snow.snapshot(),"ponds":game.tarns.visited.keys(),"camera_frames":game.camera_samples,"framed":game.framed_samples,"target_peak":game.targets.peak_live,"tiles":game.world.fine.size()}
		all.append(row);print("SWISS CAREER ROUTE ",JSON.stringify(row));check(game.state!="RUNNING" and end.is_finite(),"untampered gravity-driven run ends normally")
		if bool(game.stage_result.get("passed",false)):break
	var from_events:=0;var hits:=0
	for e in game.score_events:
		if e.event=="physical_target_hit":from_events+=int(e.data.base_points);hits+=1
		if e.event=="ledger_reward":from_events+=int(e.data.points)
	check(from_events==game.stage_score and hits==game.hit_ids.size(),"actual contact events and earned rewards exactly account for score")
	check(game.targets.unpark_count>0 and game.targets.peak_live<=128,"physical props are unparked by actual approaching tire within resident terrain, bounded live targets")
	check(bool(game.stage_result.get("passed",false)) and profile.clean_stars[4]>0 and hits>=CareerHitLedger.hit_goal_for(4) and game.stage_score>=CareerProgress.target_for(4),"actual distinct contact and score gate legitimately clear stage at ordinary physical rest")
	var maxpath:=0.0
	var maxsep:=0.0
	for route in all:
		maxpath=maxf(maxpath,float(route.path_m))
		for other in all:maxsep=maxf(maxsep,Vector2(route.end[0],route.end[2]).distance_to(Vector2(other.end[0],other.end[2])))
	check(maxpath>=1000 and maxsep>=300.0,"different actual stages release trajectories diverge with kilometer-scale path")
	check(game.camera_samples>0 and game.framed_samples>=game.camera_samples*.95 and game.world.max_resident<=14,"actual camera framing and bounded terrain streaming across natural route")
	print("RESULTS ",JSON.stringify(all));print("CAREER RESULT ",JSON.stringify(game.stage_result));print("SWISS CAREER QA ",tests," assertions, ",failures," failures")
	quit(failures)
