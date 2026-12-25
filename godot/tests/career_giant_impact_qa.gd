extends SceneTree
# Pure finite-mass budget plus physical contact and natural giant Everest
# route. Eligibility is injected ONLY to access the test tire; no movement or
# score injected. Capture mode avoids persistence.
const R=preload("res://scripts/career_runtime.gd")
const I=preload("res://scripts/career_impact_profile.gd")
var failures:=0
var checks:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func _initialize()->void:call_deferred("run")
func run()->void:
	var masses:Array[float]=[1.2,1.3,1.1,1.2,1.3,1.4,1.2,1.3]
	for m in [.36,7.711,31.751,205.0,4700.0]:
		var data:=I.solve(m,Vector3(10,0,0),Vector3.RIGHT,masses)
		check(data.momentum_error_ns<.01,"%.3f kg finite prop momentum conserved"%m)
		check(data.post_translation_j<=data.initial_translation_j+.01,"%.3f kg translational energy budget"%m)
		if m==4700.0:check(data.tire_after.x>9.9,"real heavy tire barely slowed by tiny target")
		if m<1.0:check(data.tire_after.x<0,"tiny tire rebounds against heavier target")
		print("IMPACT MODEL ",m," kg → ",data.tire_after.x," m/s, J=",data.impulse.length()," error=",data.momentum_error_ns)
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(g)
	for i in 3:await physics_frame
	var p:R.Progress=g.career.progress
	p.clean_stars=[3,3,3,3,3,3]
	p.mastery_stars=[3,3,3,3,3,3]
	p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2}
	p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	check(g._career_set_stage(0,R.Progress.Mode.MASTERY),"fixture Irish mountain")
	g._select_tire(14)
	g.aim_slider.value=0.0
	g.power_slider.value=4.0
	g.slow_enabled=false
	g.launch()
	for i in 1200:
		await physics_frame
		if not g.last_career_prop_impact.is_empty() or g.state=="RESULTS":break
	check(not g.last_career_prop_impact.is_empty(),"actual giant primary target contact used finite mass")
	if not g.last_career_prop_impact.is_empty():
		var a:Dictionary=g.last_career_prop_impact
		if a.has("fragment_momentum_error_ns"):
			# The light produce carton has a real Jolt shell; its detached
			# panels inherit measured post-collision linear/angular momentum,
			# not the old analytic aggregate impulse schema.
			check(is_equal_approx(float(a.get("source_mass_kg",0)),4700.0) and is_equal_approx(float(a.get("body_mass_kg",0)),.18) and is_equal_approx(float(a.get("fragment_mass_kg",0)),.18) and float(a.get("impact_impulse_ns",0))>0 and a.get("evidence_type","") in ["solver_manifold","solver_body_delta"],"actual 4700kg tire and .18kg carton solver contact")
			check(float(a.fragment_momentum_error_ns)<.1,"actual shell panel aggregate momentum handoff")
			check(float(a.fragment_release_energy_j)<=float(a.body_post_energy_j)+.1,"actual shell panel release does not add energy")
		else:
			check(float(a.get("momentum_error_ns",INF))<.1,"actual fragment aggregate momentum handoff")
			check(float(a.get("post_translation_j",INF))<=float(a.get("initial_translation_j",-INF))+.1,"actual fragment translation energy handoff")
		print("LIVE GIANT PROP ",a)
	g.career.cancel()
	g.tire.freeze=true
	# Geographic Stage 6 now has its own controller, so do not treat the
	# former synthetic MountainWorld Everest physics as the career stage.
	# Retain the same fixture eligibility profile, with no ultra Everest
	# result seeded. Only a genuine actual run may create that record.
	var key:="mastery:everest:ultra_mining_truck"
	check(not p.records.has(key),"fixture eligibility only, no giant Everest record seeded")
	root.remove_child(g)
	g.queue_free()
	for i in 3:await physics_frame
	var e=load("res://scenes/everest_nextgen_stage.tscn").instantiate()
	root.add_child(e)
	for i in 3:await physics_frame
	e.use_profile(p,R.Progress.Mode.MASTERY,true)
	for i in 3:await physics_frame
	check(e.world.is_true_scale_everest() and e.career.progress==p and e.career.mode==R.Progress.Mode.MASTERY,"actual geographic Stage 6 with same fixture eligibility")
	check(e.state=="READY" and e.selected_tire_id=="ultra_mining_truck" and e.career.selected_choice==0,"earned ultra giant, unpowered READY")
	check(is_equal_approx(e.tire.mass,4700.0) and is_equal_approx(e.radius,2.0145) and e.tire.inertia.is_equal_approx(R.ring_inertia(e.spec)),"actual 4700kg/4.029m body and annular inertia")
	check(e.stage_score==0 and e.hit_ids.is_empty(),"no initial score or hit injection")
	var headings:Array[float]=[90.,0.,270.,330.]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--giant-headings="):
			headings.clear()
			for angle in arg.trim_prefix("--giant-headings=").split(","):headings.append(float(angle))
	var max_drop:=0.0
	var max_path:=0.0
	var peak_impulse:=0.0
	var peak_clearance:=0.0
	var peak_speed:=0.0
	var peak_spin:=0.0
	var finishes:=0
	var beyond_valley:=false
	var offmap_after_valley:=false
	var launches:=0
	var observed_releases:=0
	var summit:Vector3=e.world.summit_position()
	for heading in headings:
		if e.state!="READY":
			if not e.retry():break
			for i in 3:await physics_frame
		# The first high-power east route is known to cross the previous
		# valley and genuinely exit the map. Try other legal lower-power
		# throws rather than accepting that earlier forced result.
		# Select the normal player-controlled formation camera so this
		# physics-focused test observes unscaled simulation time. Automatic
		# multi-beat impact slow-motion is covered by cinematic_lenses.
		if not e.director.formation_enabled:e.director.cycle_camera()
		var launch_power:=4.0 if launches==0 else .5
		check(e.launch(launch_power,heading) and is_equal_approx(e.power,launch_power),"natural ultra launch %.1f m/s at %.0f°"%[launch_power,heading])
		check(is_equal_approx(e.tire.mass,4700.0),"actual ultra mass retained on release")
		launches+=1
		var attempt_peak_impulse:=0.0
		var attempt_clearance:=0.0
		var min_height:=summit.y
		var recent_airborne:=false
		var crossing_path:=-1.0
		var max_airtime:=0.0
		var airborne_ticks:=0
		for i in 60000:
			await physics_frame
			var pos:Vector3=e.tire.position
			var clearance:float=pos.y-e.world.height(pos.x,pos.z)-e.radius
			min_height=minf(min_height,pos.y)
			attempt_peak_impulse=maxf(attempt_peak_impulse,e.tire.deformation.normal_impulse)
			attempt_clearance=maxf(attempt_clearance,clearance)
			peak_spin=maxf(peak_spin,e.tire.angular_velocity.length())
			if clearance>.45:
				airborne_ticks+=1
				recent_airborne=true
			elif recent_airborne:
				max_airtime=maxf(max_airtime,airborne_ticks/120.0)
				airborne_ticks=0
				recent_airborne=false
			if e.valley_seen and crossing_path<0.0:
				crossing_path=e.path_length
				check(e.state=="RUNNING" and not e.tire.freeze,"geographic valley visit cannot freeze an advancing tire")
			if e.state!="RUNNING":break
		if e.valley_seen:
			finishes+=1
			beyond_valley=beyond_valley or e.path_length>crossing_path+100.0
			offmap_after_valley=offmap_after_valley or (e.state=="OFF MAP" and not e.stage_result.get("passed",false))
		var end:Vector3=e.tire.position
		var drop:float=summit.y-min_height
		max_drop=maxf(max_drop,drop);max_path=maxf(max_path,e.path_length)
		peak_impulse=maxf(peak_impulse,attempt_peak_impulse);peak_clearance=maxf(peak_clearance,attempt_clearance)
		peak_speed=maxf(peak_speed,e.top_speed)
		observed_releases=e.snow_releases
		check(e.state!="RUNNING" and end.is_finite() and e.tire.linear_velocity.is_finite(),"real geographic giant attempt terminates finite")
		check(attempt_peak_impulse>1000.0,"actual loaded solver contact impulse")
		print("NATURAL GEOGRAPHIC EVEREST GIANT ",JSON.stringify({"heading":heading,"launch_mps":e.power,"summit_alt_m":e.world.altitude_m(summit.y),"end":[end.x,end.y,end.z],"end_alt_m":e.world.altitude_m(end.y),"drop_m":drop,"path_m":e.path_length,"peak_speed_mps":e.top_speed,"peak_normal_impulse_ns":attempt_peak_impulse,"peak_clearance_m":attempt_clearance,"max_airtime_s":max_airtime,"score":e.stage_score,"hits":e.hit_ids.size(),"snow_releases":e.snow_releases,"state":e.state,"result":e.stage_result,"terrain_resident_peak":e.world.max_resident,"targets_peak_live":e.targets.peak_live}))
		if bool(e.stage_result.get("passed",false)):break
	check(max_drop>1000.0 and max_path>1500.0,"actual ultra travels kilometer-scale geographic mountain")
	check(peak_speed>4.0 and peak_impulse>1000.0,"gravity accelerates and physically impacts giant")
	check(e.physical_hits>0 and e.physical_hits==e.hit_ids.size(),"real unique physical hit evidence without repetition")
	check(observed_releases>0 and e.snow_peak_bodies<=64 and e.world.max_resident<=14,"real snow releases and bounded geographic streaming")
	var hit_events:=0
	var score_from_events:=0
	for event in e.score_events:
		if event.event=="physical_target_hit":
			if float(event.data.normal_impulse_ns)>0.0:hit_events+=1
			score_from_events+=int(event.data.base_points)
		if event.event=="ledger_reward":score_from_events+=int(event.data.points)
	check(hit_events==e.physical_hits and score_from_events==e.stage_score,"physical target and ledger reward events exactly conserve score")
	var passed:bool=e.stage_result.get("passed",false)
	var valid_reason:bool=e.state=="RUN COMPLETE"
	check(int(e.stage_result.get("hits",0))>=CareerHitLedger.HIT_GOALS[5] and e.stage_score>=R.Progress.STAGE_GOALS[5],"actual giant fulfills unchanged score and genuine physical-hit gate")
	check(beyond_valley and offmap_after_valley,"actual geographic ultra travels beyond former finish; boundary failure cannot award a clear")
	check(passed==valid_reason,"only an actual normal rest clears after the real hit/score goals")
	var record:Dictionary=p.records.get(key,{})
	check(record.get("best_hits",0)==e.physical_hits and (record.get("clears",0)>0 if passed else record.get("clears",0)==0 and record.get("best_stars",0)==0),"actual ultra Everest mastery record only reflects natural result, never seeded eligibility")
	if passed:check(record.get("best_score",0)==e.stage_score,"actual rest records exact score")
	print("GEOGRAPHIC GIANT SUMMARY launches=",launches," valley_finishes=",finishes," max_drop=",max_drop," max_path=",max_path," peak_clearance=",peak_clearance," peak_spin=",peak_spin," peak_impulse_ns=",peak_impulse," peak_speed=",peak_speed," score=",e.stage_score," hits=",e.physical_hits," passed=",passed," record=",record)
	print("CAREER GIANT IMPACT QA checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
