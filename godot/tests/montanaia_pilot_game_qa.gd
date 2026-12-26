extends SceneTree
## Actual full game scene, ordinary UI launch controls. Initial fixture
## eligibility only is seeded, as in existing Dolomite career QA.
func _initialize()->void:call_deferred("run")
func run()->void:
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 2:g.career.progress.clean_stars[i]=2;g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(2,CareerProgress.Mode.CAREER):quit(2);return
	for i in 4:await physics_frame
	var p:=g.world.regional_profile as MontanaiaPilotTerrain
	if p==null or not p.loaded:printerr("FAIL actual Montanaia profile");quit(3);return
	print("MONTANAIA GAME PROFILE ",JSON.stringify(p.survey_snapshot())," habitat=",JSON.stringify(g.world.regional_upland_landscape.snapshot() if g.world.regional_upland_landscape!=null else {}))
	g._select_tire(3)
	g.slow_enabled=false
	var shots:Array=[]
	var hit_evidence_ok:=false
	for bearing in [162.5,135.0,180.0,90.0,225.0,45.0,270.0,0.0]:
		if g.state=="RESULTS":g.advance()
		if g.state!="READY" or g.biome!=2:quit(4);return
		g.aim_slider.value=bearing if bearing<=180.0 else bearing-360.0
		g.power_slider.value=g.power_slider.max_value
		await physics_frame
		var initial:Vector3=g.tire.position
		g.launch();var observed:=0
		while g.state=="RUNNING" and observed<36000:
			await physics_frame;observed+=1
			if observed%3600==0:print("MONTANAIA LIVE ",bearing," sec=",g.time," path=",g.total_path," score=",g.stage_score," hits=",g.career_hits.hits.size())
		var shot:Dictionary={"bearing":bearing,"power":g.power_slider.value,"tire":g.career.selected_id,"path_m":g.total_path,"score":g.stage_score,"hit_ids":g.career_hits.hits.keys(),"hit_evidence":g.career_hits.hits.duplicate(true),"duration":g.time,"actual_drop":initial.y-g.tire.position.y,"state":g.state,"failed":g.run_failed,"stars":g.run_stars,"rest":g.run_rest.snapshot()}
		shots.append(shot);print("MONTANAIA GAME SHOT ",JSON.stringify(shot))
		if g.state!="RESULTS":quit(5);return
		for hit in g.career_hits.hits.values():
			hit_evidence_ok=hit_evidence_ok or (float(hit.get("evidence_ns",0.0))>0.0 and float(hit.get("speed_mps",0.0))>=1.2)
		if hit_evidence_ok and g.stage_score>0 and g.total_path>50.0:
			print("PASS actual unforced career launch, solver-hit and score evidence; not necessarily career clearance")
			quit(0);return
	print("FAIL no genuine scored target contact in bounded ordinary shots ",JSON.stringify(shots));quit(6)
