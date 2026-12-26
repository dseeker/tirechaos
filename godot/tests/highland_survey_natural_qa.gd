extends SceneTree
# Actual existing clean-career stage gate. Fixture seeds only prerequisite
# Irish silver medal, no injected hits, terrain changes, position or force.
func _initialize()->void:call_deferred("run")
func run()->void:
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	g.career.progress.clean_stars[0]=2;g.career.progress.clean_scores[0]=1265
	if not g._career_set_stage(1,CareerProgress.Mode.CAREER):quit(2);return
	for i in 4:await physics_frame
	if g.world.regional_profile==null or not g.world.regional_profile.has_method("highland_survey_snapshot"):quit(3);return
	g._select_tire(2);g.slow_enabled=false
	var shots:Array=[]
	for volley in 2:
		for idx in 8:
			if g.state=="RESULTS":g.advance()
			if g.state!="READY" or g.biome!=1:quit(4);return
			var heading:=float(idx*45)+22.5*volley
			g.aim_slider.value=heading
			g.power_slider.value=g.power_slider.max_value if volley==0 else lerpf(g.power_slider.min_value,g.power_slider.max_value,.85)
			await physics_frame
			var initial:Vector3=g.tire.position
			g.launch();var observed:=0
			while g.state=="RUNNING" and observed<72000:
				await physics_frame;observed+=1
				if observed%6000==0:print("HIGHLAND SURVEY NATURAL SAMPLE ",heading," time=",g.time," path=",g.total_path," hits=",g.career_hits.hits.size())
			var row:Dictionary={"heading":heading,"power":g.power_slider.value,"tire":g.career.selected_id,"path_m":g.total_path,"actual_drop_m":initial.y-g.tire.position.y,"duration":g.time,"score":g.stage_score,"hit_ids":g.career_hits.hits.keys(),"hit_evidence":g.career_hits.hits.duplicate(true),"state":g.state,"failed":g.run_failed,"stars":g.run_stars,"rest":g.run_rest.snapshot()}
			shots.append(row);print("HIGHLAND SURVEY NATURAL SHOT ",JSON.stringify(row))
			if g.state!="RESULTS":quit(5);return
			if g.run_stars>0:
				var evidence:=true
				for hit in g.career_hits.hits.values():evidence=evidence and float(hit.get("evidence_ns",0.))>0. and float(hit.get("speed_mps",0.))>=1.2
				var valid:bool=evidence and not g.run_failed and g.career_hits.hits.size()>=CareerHitLedger.HIT_GOALS[1] and g.stage_score>=CareerProgress.STAGE_GOALS[1] and g.career.progress.clean_stars[1]>0
				print("HIGHLAND SURVEY NATURAL CLEAN ",JSON.stringify({"valid":valid,"shots":shots,"record":g.career.last_result}))
				print(("PASS " if valid else "FAIL ")+"actual qualified naturally rested Highland clean career clear with unique physical contacts")
				quit(0 if valid else 6);return
	print("HIGHLAND SURVEY NATURAL NOT CLEARED ",JSON.stringify(shots));quit(7)
