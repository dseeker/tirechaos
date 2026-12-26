extends SceneTree
# Actual existing clean-career stage gate. Fixture seeds only prerequisite
# Irish silver medal, no injected hits, terrain changes, position or force.
# Intentional manual aim at real nearby supply cartons, correcting for the
# observed terrain deflection in the actual compass sweep. The route chooses
# target headings; it does not place targets on a trajectory or move them.
const TARGET_PLAN:=[["B1-SITE-15",3.75],["B1-SITE-30",-1.5],["B1-SITE-45",0.5],["B1-SITE-10",1.25],["B1-SITE-20",2.0],["B1-SITE-50",-0.5],["B1-SITE-00",-1.25],["B1-SITE-35",-0.5],["B1-SITE-05",2.0],["B1-SITE-25",3.0],["B1-SITE-40",-0.5],["B1-SITE-55",-0.75],["B1-SITE-45",2.5],["B1-SITE-10",-0.75],["B1-SITE-20",4.0],["B1-SITE-00",-3.25]]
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
	for plan in TARGET_PLAN:
		if g.state=="RESULTS":g.advance()
		if g.state!="READY" or g.biome!=1:quit(4);return
		var id:String=plan[0]
		if g.career_hits.hits.has(id):continue
		var target:=g.world.targets.get_node_or_null(id) as DescentTarget
		if target==null or not is_instance_valid(target.light_body) or target.broken:
			print("HIGHLAND INTENTIONAL ROUTE SKIP ",id," unavailable");continue
		var intended:Vector3=target.light_body.global_position
		var initial:Vector3=g.tire.position
		var delta:=intended-initial
		var distance:=Vector2(delta.x,delta.z).length()
		if distance<5. or distance>16.:continue
		var heading:=fposmod(rad_to_deg(atan2(delta.z,delta.x))+90.+float(plan[1]),360.)
		g.aim_slider.value=heading
		g.power_slider.value=g.power_slider.max_value
		await physics_frame
		initial=g.tire.position
		print("HIGHLAND INTENTIONAL LAUNCH ",JSON.stringify({"target":id,"target_position":str(intended),"horizontal_distance_m":distance,"user_aim_deg":g.aim_slider.value,"user_power_mps":g.power_slider.value}))
		g.launch();var observed:=0
		while g.state=="RUNNING" and observed<72000:
			await physics_frame;observed+=1
			if observed%6000==0:print("HIGHLAND SURVEY NATURAL SAMPLE ",heading," time=",g.time," path=",g.total_path," hits=",g.career_hits.hits.size())
		var row:Dictionary={"intended_target":id,"heading":heading,"power":g.power_slider.value,"tire":g.career.selected_id,"path_m":g.total_path,"actual_drop_m":initial.y-g.tire.position.y,"duration":g.time,"score":g.stage_score,"hit_ids":g.career_hits.hits.keys(),"hit_evidence":g.career_hits.hits.duplicate(true),"state":g.state,"failed":g.run_failed,"stars":g.run_stars,"rest":g.run_rest.snapshot()}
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
