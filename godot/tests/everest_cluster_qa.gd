extends SceneTree
# Explicit RAM-only prior history; no target or score injection.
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
		p.clean_stars[i]=2;p.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
		if i<5:p.mastery_stars[i]=2;p.mastery_scores[i]=p.clean_scores[i]
	p.selected_tire="tractor"
	return p
func run()->void:
	var game:=load("res://scenes/everest_nextgen_stage.tscn").instantiate() as Node3D
	root.add_child(game);await frames(3)
	game.use_profile(profile(),CareerProgress.Mode.MASTERY,true)
	check(game.career.choose_equip(5),"actual earned cluster equip")
	game._setup_stage();await frames(3)
	check(game.state=="READY" and game.launch(10.,90.) and game.companions.size()==2 and game.power_spent,"one charge launches three actual bodies")
	var real_physical:=true
	for actor in game.companions:
		var col:=actor.get_child(0) as CollisionShape3D
		var shape:=col.shape as CylinderShape3D
		if not (is_equal_approx(actor.mass,game.tire.mass) and actor.inertia.is_equal_approx(game.tire.inertia) and is_equal_approx(shape.radius,game.radius) and is_equal_approx(shape.height,float(game.spec.width)) and actor!=game.tire and actor.contact_monitor and actor.collision_mask==3 and actor.linear_velocity.length()>9.9):real_physical=false
	check(real_physical,"actual companion finite mass/inertia/collider/launch velocity, contact monitoring")
	var separation:=0.0
	for i in 28800:
		await physics_frame
		for actor in game.companions:
			separation=maxf(separation,actor.position.distance_to(game.tire.position))
		if game.state!="RUNNING":break
	var hit_events:=0
	var companion_hits:=0
	var score:=0
	var distinct:Dictionary={}
	for ev in game.events:
		if ev.event=="physical_target_hit" and float(ev.data.normal_impulse_ns)>0.:
			hit_events+=1;score+=int(ev.data.base_points)
			distinct[ev.data.id]=true
			if ev.data.source!="tire":companion_hits+=1
		if ev.event=="ledger_reward":score+=int(ev.data.points)
	check(separation>10. and companion_hits>0,"natural divergent companion path and genuine solver hit")
	check(distinct.size()==hit_events and hit_events==game.hit_ids.size() and game.stage_score==score,"union of primary and companions conserved unique hit score")
	check(game.world.max_resident<=18 and game.targets.peak_live<=350,"bounded physical tiles and target residency across actual divergent routes")
	check(game.companions.is_empty() and game.stage_result.get("ability_used",false),"all companion bodies retired at actual result; assisted record preserved")
	print("NATURAL CLUSTER ",JSON.stringify({"state":game.state,"score":score,"hits":hit_events,"companion_hits":companion_hits,"peak_separation_m":separation,"path_m":game.path_length,"peak_tiles":game.world.max_resident,"peak_targets":game.targets.peak_live,"result":game.stage_result}))
	print("EVEREST CLUSTER QA %d assertions, %d failures"%[checks,failures])
	quit(failures)
