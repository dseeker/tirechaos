extends SceneTree
## Actual normal career load and launch. Only previous stage eligibility
## fixture is seeded; no tire/target/score/physics position manipulation.
func _initialize()->void:call_deferred("run")
func run()->void:
	var profile:=CareerProgress.new()
	for i in 5:profile.clean_stars[i]=2;profile.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	profile.selected_tire="tractor"
	var g=load("res://scenes/everest_nextgen_stage.tscn").instantiate();root.add_child(g)
	for i in 3:await physics_frame
	if g.state!="LOCKED":quit(2);return
	g.use_profile(profile,CareerProgress.Mode.CAREER,true)
	for i in 3:await physics_frame
	if g.state!="READY" or g.selected_tire_id!="tractor" or not g.world.survey_relief_visual:quit(3);return
	if "--everest-sentinel-art" in OS.get_cmdline_user_args() and not g.world.sentinel_art:quit(4);return
	if not g.launch(10.0,90.0):quit(5);return
	var ticks:=0
	while g.state=="RUNNING" and ticks<60000:
		await physics_frame;ticks+=1
		if ticks%6000==0:print("EVEREST SENTINEL LIVE ",ticks," path=",g.path_length," score=",g.stage_score," hits=",g.physical_hits)
	var p:Vector3=g.tire.position
	var hit_evidence:Array=[]
	var score_sum:=0
	for e in g.score_events:
		if e.event=="physical_target_hit":
			hit_evidence.append(e.data);score_sum+=int(e.data.base_points)
		if e.event=="ledger_reward":score_sum+=int(e.data.points)
	var shot={"path_m":g.path_length,"drop_m":g.world.summit_position().y-p.y,"end":[p.x,p.y,p.z],"score":g.stage_score,"score_sum":score_sum,"actual_hit_count":g.physical_hits,"state":g.state,"snow_releases":g.snow_releases,"top_speed":g.top_speed,"ticks":ticks,"real_hit_evidence":hit_evidence,"result":g.stage_result,"max_resident":g.world.max_resident}
	var valid:bool=g.state!="RUNNING" and g.path_length>1000. and g.physical_hits>0 and score_sum==g.stage_score
	print("EVEREST SENTINEL SHOT ",JSON.stringify(shot))
	print(("PASS " if valid else "FAIL ")+"actual normal measured-terrain route, solver and score ledger")
	quit(0 if valid else 6)
