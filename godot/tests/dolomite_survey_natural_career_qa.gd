extends SceneTree
## Genuine multi-shot career attempt after two legitimate prerequisite
## stages simulated by fixture only. No injected velocity, target changes,
## score, hit, tire or physics modifications. User-visible controls only.
func _initialize()->void:call_deferred("run")
func run()->void:
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 2:g.career.progress.clean_stars[i]=2;g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(2,CareerProgress.Mode.CAREER):quit(2);return
	for i in 4:await physics_frame
	if not g.world.regional_profile is DolomiteSurveyTerrain:quit(3);return
	g._select_tire(3)
	g.slow_enabled=false
	var shots:Array=[]
	for volley in 2:
		for idx in 8:
			if g.state=="RESULTS":g.advance()
			if g.state!="READY" or g.biome!=2:quit(4);return
			var bearing:=float(idx*45)+22.5*volley
			g.aim_slider.value=bearing
			g.power_slider.value=g.power_slider.max_value if volley==0 else lerpf(g.power_slider.min_value,g.power_slider.max_value,.85)
			await physics_frame
			var initial:Vector3=g.tire.position
			g.launch();var observed:=0
			while g.state=="RUNNING" and observed<72000:
				await physics_frame;observed+=1
				if observed%6000==0:print("SCHLERN CAREER SAMPLE ",bearing," seconds=",g.time," path=",g.total_path," hits=",g.career_hits.hits.size())
			var result:Dictionary={"bearing":bearing,"launch":g.career_hits.launches,"power":g.power_slider.value,"tire":g.career.selected_id,"path_m":g.total_path,"score":g.stage_score,"hit_ids":g.career_hits.hits.keys(),"hit_evidence":g.career_hits.hits.duplicate(true),"duration":g.time,"actual_drop":initial.y-g.tire.position.y,"state":g.state,"failed":g.run_failed,"stars":g.run_stars,"rest":g.run_rest.snapshot()}
			shots.append(result);print("SCHLERN CAREER SHOT ",JSON.stringify(result))
			if g.state!="RESULTS":quit(5);return
			if g.run_stars>0:
				var evidence_ok:=true
				for hit in g.career_hits.hits.values():evidence_ok=evidence_ok and float(hit.get("evidence_ns",0.0))>0.0 and float(hit.get("speed_mps",0.0))>=1.2
				var valid:bool=evidence_ok and not g.run_failed and g.career_hits.hits.size()>=CareerHitLedger.HIT_GOALS[2] and g.stage_score>=CareerProgress.STAGE_GOALS[2] and g.career.progress.clean_stars[2]>0
				print("SCHLERN ACTUAL CLEAN ",JSON.stringify({"valid":valid,"shots":shots,"record":g.career.last_result,"stream":g.world.regional_upland_landscape.snapshot() if g.world.regional_upland_landscape!=null else {}}))
				print(("PASS " if valid else "FAIL ")+"actual natural career clearance with genuine solver-ledger contacts and earned stars");quit(0 if valid else 6);return
	print("SCHLERN NOT CLEARED ",JSON.stringify(shots));quit(7)
