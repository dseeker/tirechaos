extends SceneTree
## Actual optional summit/SW shoulder campaign launches, new in-memory prior
## qualification only. No injected score or body position after release.
## The two shoulder bearings are deliberately different legal throw directions.
## Contact and rebound order can change which one finds the long corridor;
## require both a successful long descent and genuine short physical rest.
var tests:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:int)->void:
	for i in n:await physics_frame
func fixture()->CareerProgress:
	var p:=CareerProgress.new()
	for i in 4:p.clean_stars[i]=2;p.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	p.selected_tire="suv";return p
func run()->void:
	var game=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
	var results:Array[Dictionary]=[]
	for route in [[3,225.0],[4,120.0],[4,135.0]]:
		game.use_profile(fixture(),CareerProgress.Mode.CAREER,true);await frames(3)
		check(game.select_release(route[0]),"actual optional ridge selected in earned career")
		await frames(3)
		check(game.launch(14.0,route[1]),"actual optional seat releases legal SUV at world compass bearing")
		var launch:Vector3=game.tire.position
		for tick in 900*120:
			await physics_frame
			if game.state!="RUNNING":break
		var end:Vector3=game.tire.position
		var radial:float=game.world.progress_distance(end)
		var terminal:Dictionary={}
		for e in game.events:
			if e.event=="run_complete":terminal=e.data
		var m:Dictionary=terminal.get("final_motion",{})
		var ended:bool=game.state=="RUN COMPLETE" and end.is_finite() and float(m.get("rest_seconds",0.0))>=2.0 and float(m.get("rest_drift_m",INF))<=.08 and float(m.get("linear_mps",INF))<=.18 and float(m.get("rim_mps",INF))<=.18 and (bool(m.get("supported",false)) or bool(m.get("sleeping",false)))
		var row={"seat":route[0],"bearing":route[1],"state":game.state,"path_m":game.path_length,"radial_m":radial,"bearing_end_deg":game.world.actual_bearing(end),"drop_m":launch.y-end.y,"end_xyz":[end.x,end.y,end.z],"hits":game.hit_ids.size(),"score":game.stage_score,"pond_entries":game.tarns.water_entries,"valley":game.world.valley_tag(end),"camera_frames":game.camera_samples,"framed":game.framed_samples,"target_peak":game.targets.peak_live,"tiles":game.world.max_resident,"final_motion":m,"passed":bool(game.stage_result.get("passed",false)),"long_pass":game.path_length>500.0 and launch.y-end.y>100.0 and bool(game.stage_result.get("passed",false)) and game.stage_score>=CareerProgress.target_for(4) and game.hit_ids.size()>=CareerHitLedger.hit_goal_for(4),"short_rest":game.path_length>100.0 and game.path_length<500.0 and launch.y-end.y>20.0 and game.hit_ids.size()>0 and not bool(game.stage_result.get("passed",false))}
		results.append(row);print("OPTIONAL NATURAL CAREER ",JSON.stringify(row))
		check(ended,"actual optional route terminates only after genuine supported physical rest")
		if route[0]==3:
			check(game.path_length>500.0 and launch.y-end.y>100.0 and game.hit_ids.size()>0,"actual optional summit physically ends after meaningful natural descent and real contact")
		else:
			check(game.hit_ids.size()>0,"alternate legal shoulder throw makes real physical contact")
		check(game.path_length>=radial-.05 and game.camera_samples>0 and game.framed_samples>=game.camera_samples*.95 and game.world.max_resident<=14,"actual path vs radial measurement, framed camera and bounded terrain")
		var from_events:=0;var hits:=0
		for e in game.score_events:
			if e.event=="physical_target_hit":from_events+=int(e.data.base_points);hits+=1
			if e.event=="ledger_reward":from_events+=int(e.data.points)
		check(from_events==game.stage_score and hits==game.hit_ids.size(),"optional route score exactly conserved from actual events")
	var a:Dictionary=results[0];var b:Dictionary=results[1]
	check(Vector2(a.end_xyz[0],a.end_xyz[2]).distance_to(Vector2(b.end_xyz[0],b.end_xyz[2]))>500.0,"actual selected radial optional stations reach genuinely distinct endpoints")
	var c:Dictionary=results[2]
	check((bool(b.long_pass) and bool(c.short_rest)) or (bool(c.long_pass) and bool(b.short_rest)),"shoulder route set contains both a meaningful natural career-clear descent and a legitimate shorter nonpassing rest")
	check(Vector2(b.end_xyz[0],b.end_xyz[2]).distance_to(Vector2(c.end_xyz[0],c.end_xyz[2]))>100.0,"distinct deliberate throws from the same optional shoulder produce genuinely different physical endpoints")
	print("SWISS OPTIONAL RADIAL CAREER QA %d assertions, %d failures"%[tests,failed]);quit(failed)
