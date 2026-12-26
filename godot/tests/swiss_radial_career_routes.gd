extends SceneTree
## Actual optional summit/SW shoulder campaign launches, new in-memory prior
## qualification only. No injected score or body position after release.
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
	for route in [[3,225.0],[4,135.0]]:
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
		var row={"seat":route[0],"bearing":route[1],"state":game.state,"path_m":game.path_length,"radial_m":radial,"bearing_end_deg":game.world.actual_bearing(end),"drop_m":launch.y-end.y,"end_xyz":[end.x,end.y,end.z],"hits":game.hit_ids.size(),"score":game.stage_score,"pond_entries":game.tarns.water_entries,"valley":game.world.valley_tag(end),"camera_frames":game.camera_samples,"framed":game.framed_samples,"target_peak":game.targets.peak_live,"tiles":game.world.max_resident}
		results.append(row);print("OPTIONAL NATURAL CAREER ",JSON.stringify(row))
		check(game.state!="RUNNING" and end.is_finite() and game.path_length>500.0,"actual optional route physically ends after meaningful natural descent")
		check(game.path_length>=radial-.05 and game.camera_samples>0 and game.framed_samples>=game.camera_samples*.95 and game.world.max_resident<=14,"actual path vs radial measurement, framed camera and bounded terrain")
		var from_events:=0;var hits:=0
		for e in game.score_events:
			if e.event=="physical_target_hit":from_events+=int(e.data.base_points);hits+=1
			if e.event=="ledger_reward":from_events+=int(e.data.points)
		check(from_events==game.stage_score and hits==game.hit_ids.size(),"optional route score exactly conserved from actual events")
	var a:Dictionary=results[0];var b:Dictionary=results[1]
	check(Vector2(a.end_xyz[0],a.end_xyz[2]).distance_to(Vector2(b.end_xyz[0],b.end_xyz[2]))>500.0,"actual selected radial optional stations reach genuinely distinct endpoints")
	print("SWISS OPTIONAL RADIAL CAREER QA %d assertions, %d failures"%[tests,failed]);quit(failed)
