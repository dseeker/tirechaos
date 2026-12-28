extends SceneTree
# Real next-generation scene, no score/target/position injection.
const Runtime=preload("res://scripts/career_runtime.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func _initialize()->void:call_deferred("run")
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	for i in 12:await physics_frame
	check(g.next_gen_career and g.state=="READY","explicit next generation scene")
	check(is_equal_approx(g.tire.mass,.36),"real 360 g child tire")
	var spec:Dictionary=g.base_tire_spec()
	check(is_equal_approx(spec.radius,.2075) and is_equal_approx(spec.width,.055),"real inflated section")
	var shape: CylinderShape3D=g.tire.get_child(0).shape
	check(is_equal_approx(shape.radius,.2075) and is_equal_approx(shape.height,.055),"true collision proxy dimensions")
	check(g.tire.inertia.is_equal_approx(Runtime.ring_inertia(spec)),"annular mass inertia")
	check(is_equal_approx(g.power_slider.max_value,13),"class-specific velocity limit")
	g._select_tire(14)
	check(g.career.selected_id=="child_bike","locked legendary tire cannot be selected")
	check(not g._career_set_stage(5,Runtime.Progress.Mode.PRACTICE),"locked practice stage cannot bypass ladder")
	check(not g._career_set_stage(0,Runtime.Progress.Mode.MASTERY),"mastery mode locked")
	g._toggle_garage()
	check(g.career_panel.visible and g.career_panel.rows.size()==15,"garage shows all fifteen types")
	g.career_panel.hide()
	check(g.campaign_powerups.stock.is_empty(),"no legacy clean powers")
	g.slow_enabled=false
	# Physical rest replaced the old valley/clock stop. Make genuine
	# contact/score attempts before qualification; once eligible, choose
	# ordinary low-force varied bearings to seek a real supported rest.
	# This is a legal player strategy, not an assumed deterministic route.
	var started=false
	var headings:=[0.0,-30.0,30.0,-6.0,6.0,-45.0,45.0,15.0,-15.0,0.0]
	var rest_bearings:=[70.0,-70.0,135.0,-135.0,180.0,0.0,30.0,-30.0,60.0,-60.0]
	var rest_attempts:=0
	var actual_attempts:=0
	for i in headings.size():
		if g.state!="READY":break
		var ledger:Dictionary=g.career_hits.snapshot()
		var genuine:=true
		for id in g.career_hits.hits:
			var hit:Dictionary=g.career_hits.hits[id]
			genuine=genuine and not String(id).is_empty() and float(hit.evidence_ns)>0.0 and float(hit.speed_mps)>=1.2 and int(hit.launch)>0
		var qualified:bool=g.stage_score>=Runtime.Progress.target_for(g.biome) and int(ledger.hit_count)>=CareerHitLedger.hit_goal_for(g.biome)
		check(genuine and int(ledger.hit_count)==g.career_hits.hits.size(),"existing cumulative hit ledger contains genuine distinct physical evidence")
		var requested_power:float=g.power_slider.min_value if qualified else 13.0
		var requested_aim:float=rest_bearings[rest_attempts] if qualified else headings[i]
		if qualified:rest_attempts+=1
		check(requested_power>=g.power_slider.min_value and requested_power<=g.power_slider.max_value and requested_aim>=g.aim_slider.min_value and requested_aim<=g.aim_slider.max_value,"chosen power and heading use actual legal launch controls")
		g.power_slider.value=requested_power
		g.aim_slider.value=requested_aim
		check(is_equal_approx(g.power_slider.value,requested_power) and is_equal_approx(g.aim_slider.value,requested_aim),"legal launch control values remain authoritative")
		var prior_shots:int=g.shots
		var prior_run:int=g.run_id
		g.launch()
		if g.state=="RUNNING":started=true
		actual_attempts+=1
		check(g.state=="RUNNING" and g.shots==prior_shots-1 and g.run_id==prior_run+1 and not g.tire.freeze,"one actual legal tire launch consumes exactly one shot")
		for j in 28800:
			await physics_frame
			if g.state=="RESULTS":break
		check(g.state=="RESULTS","real run terminates")
		print("CAREER REAL attempt ",i," qualified before ",qualified," aim ",requested_aim," power ",requested_power," score ",g.stage_score," distance ",g.distance," cause ",g.career.last_result.get("stars",0)," path ",g.total_path," shots ",g.shots," unique hits ",g.career_hits.hits.size())
		if g.state!="RESULTS":break
		var r:Dictionary=g.career.last_result
		var metrics:Dictionary=r.get("challenge_metrics",{})
		check(g.tire.freeze and g.tire.global_position.is_finite() and g.career.attempt_serial==-1 and int(r.get("score",-1))==g.stage_score and int(r.get("hits",-1))==g.career_hits.hits.size() and int(metrics.get("hit_count",-1))==g.career_hits.hits.size() and metrics.get("hit_ids",[])==g.career_hits.hits.keys(),"actual terminal consumed attempt and matches real unique-hit and score ledger")
		if g.world.outside_map(g.tire.global_position):
			check(g.run_failed and not bool(r.get("passed",false)) and int(r.get("stars",-1))==0 and g.run_stars==0 and g.career.progress.clean_stars[0]==0 and not g.career.progress.can_select_tire("adult_bike") and r.get("tires",[true]).is_empty() and r.get("abilities",[true]).is_empty() and r.get("liveries",[true]).is_empty() and not bool(r.get("mastery_unlocked",true)),"actual outside-map terminal cannot award any clear or unlock")
		else:
			var rest:Dictionary=g.run_rest.snapshot()
			check(not g.run_failed and (rest.supported or rest.sleeping) and float(rest.rest_seconds)>=2.0 and float(rest.rest_drift_m)<=.08 and float(rest.linear_mps)<=.18 and float(rest.rim_mps)<=.18 and g.tire.linear_velocity.length()<=.18 and g.tire.angular_velocity.length()*float(g.effective_spec().radius)<=.18,"actual inside-map terminal requires supported physical rest")
			var met:bool=g.stage_score>=Runtime.Progress.target_for(g.biome) and g.career_hits.hits.size()>=CareerHitLedger.hit_goal_for(g.biome)
			check(bool(r.get("passed",false))==met and (g.run_stars>0)==met,"only genuine score and hit quota at supported rest grants a clear")
		if g.run_stars>0:break
		var retained_score:int=g.stage_score
		var retained_hits:Dictionary=g.career_hits.hits.duplicate(true)
		g.advance()
		for j in 3:await physics_frame
		check(g.state=="READY" and g.stage_score==retained_score and g.career_hits.hits==retained_hits and g.shots==(prior_shots-1 if prior_shots>1 else 5),"normal Continue preserves exact real stage score/hits and refills only exhausted volley")
	check(actual_attempts>0 and actual_attempts<=headings.size(),"bounded actual launch count unchanged")
	check(started,"real physics launch")
	check(g.career.attempt_serial==-1,"live finish consumed correct attempt token")
	check(g.career.progress.records.size()>0,"real completed run recorded")
	check(g.run_stars>0 and g.career.progress.can_select_tire("adult_bike"),"real first mountain clear unlocks adult bike")
	check(g.career_hits.hits.size()>=CareerHitLedger.HIT_GOALS[0],"natural starter unlock includes genuine unique physical hit quota")
	var total:int=g.campaign_score
	g.advance()
	for i in 3:await physics_frame
	check(g.biome==1 and g.campaign_score==total,"new stage and score conserved")
	g._select_tire(1)
	check(g.career.selected_id=="adult_bike" and is_equal_approx(g.tire.mass,1.1),"earned adult bike physically spawns")
	print("CAREER RUNTIME QA failures=",failures," final result=",g.career.last_result)
	quit(1 if failures>0 else 0)
