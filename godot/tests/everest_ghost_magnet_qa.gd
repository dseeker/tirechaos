extends SceneTree
# Prior-history eligibility only seeded; actual natural solver runs.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func frames(n:int)->void:
	for i in n:await physics_frame
func profile()->CareerProgress:
	var p:=CareerProgress.new()
	for i in 6:
		p.clean_stars[i]=2
		p.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
		if i<5:
			p.mastery_stars[i]=2;p.mastery_scores[i]=p.clean_scores[i]
	p.selected_tire="tractor"
	return p
func equip(game:Node3D,choice:int)->void:
	game.use_profile(profile(),CareerProgress.Mode.MASTERY,true)
	check(game.career.choose_equip(choice),"earned equip "+str(choice))
	game._setup_stage()
	await frames(3)
func conserved(game:Node3D)->bool:
	var hit_events:=0
	var score:=0
	for ev in game.events:
		if ev.event=="physical_target_hit" and float(ev.data.normal_impulse_ns)>0.:
			hit_events+=1;score+=int(ev.data.base_points)
		if ev.event=="ledger_reward":score+=int(ev.data.points)
	return hit_events==game.hit_ids.size() and game.stage_score==score and hit_events>0
func run()->void:
	var game:=load("res://scenes/everest_nextgen_stage.tscn").instantiate() as Node3D
	root.add_child(game)
	await frames(3)
	await equip(game,2)
	check(game.state=="READY" and game.launch(10.,90.) and game.ghost_armed and game.power_spent,"ghost arms on actual authorized launch")
	var phased_id:=""
	var phase_no_award:=false
	var restored:=false
	var terrain_intact:=true
	for i in 60000:
		await physics_frame
		for body in game.tire.get_collision_exceptions():
			if is_instance_valid(body) and body.is_in_group("everest_snow_surface"):terrain_intact=false
		if phased_id.is_empty() and not game.ghost_armed:
			for ev in game.events:
				if ev.event=="ghost_pass":phased_id=ev.data.id
			phase_no_award=not phased_id.is_empty() and not game.hit_ids.has(phased_id)
		if not phased_id.is_empty() and game.ghost_exceptions.is_empty() and game.state=="RUNNING":restored=true
		if game.state!="RUNNING":break
	check(not phased_id.is_empty() and phase_no_award,"natural first genuine overlap phased without synthetic contact score")
	check(terrain_intact and restored,"terrain collision never excepted, target collision restored after clearance")
	check(game.event_counts.get("ghost_pass",0)==1 and game.event_counts.get("ghost_restored",0)==1,"one physical phase and one restore per charge")
	check(conserved(game) and game.stage_result.get("ability_used",false),"natural ghost release conserved score and marked assistance")
	print("NATURAL GHOST ",JSON.stringify({"phased_id":phased_id,"events":game.event_counts,"state":game.state,"score":game.stage_score,"hits":game.hit_ids.size(),"path_m":game.path_length,"result":game.stage_result}))
	await equip(game,6)
	check(game.state=="READY" and game.launch(10.,90.) and not game.power_spent,"magnet only activates when requested after launch")
	var activation:=false
	var forces:=0
	for i in 60000:
		await physics_frame
		if not activation:
			for body in game.targets.live.values():
				if not is_instance_valid(body) or body.freeze or not body.get_meta("ferromagnetic",false):continue
				var distance:float=game.tire.position.distance_to(body.position)
				if distance>.7 and distance<10.5:
					activation=game.activate_power();break
		if game.state!="RUNNING":break
	var force_evidence:=true
	var nonmagnetic:=false
	for ev in game.events:
		if ev.event=="magnet_force":
			forces+=1
			var f:Vector3=Vector3(ev.data.force[0],ev.data.force[1],ev.data.force[2])
			var reaction:Vector3=Vector3(ev.data.reaction[0],ev.data.reaction[1],ev.data.reaction[2])
			if not (f+reaction).is_zero_approx() or ev.data.distance_m>11. or ev.data.force_n<=0.:force_evidence=false
			for list in game.targets.placements.values():
				for p in list:
					if p.id==ev.data.id and p.category!="crate":nonmagnetic=true
	check(activation and forces>0 and force_evidence and not nonmagnetic,"actual natural nearby steel targets get bounded forces, equal opposite tire reaction; no ice/rock attraction")
	check(game.event_counts.get("magnet_enter",0)==1 and game.event_counts.get("magnet_exit",0)==1 and game.magnet_remaining==0.,"one charge and field expires")
	check(conserved(game) and game.stage_result.get("ability_used",false),"natural magnet release only scores genuine solver contacts + ledger")
	print("NATURAL MAGNET ",JSON.stringify({"force_targets":forces,"events":game.event_counts,"state":game.state,"score":game.stage_score,"hits":game.hit_ids.size(),"path_m":game.path_length,"result":game.stage_result}))
	print("EVEREST GHOST MAGNET QA %d assertions, %d failures"%[checks,failures])
	quit(failures)
