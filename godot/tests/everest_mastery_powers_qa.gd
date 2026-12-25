extends SceneTree
# Seeded prior-history eligibility only, no injected hits or score.
var failures:=0
var checks:=0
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
			p.mastery_stars[i]=2
			p.mastery_scores[i]=p.clean_scores[i]
	p.selected_tire="tractor"
	return p
func equip(game:Node3D,choice:int)->void:
	game.use_profile(profile(),CareerProgress.Mode.MASTERY,true)
	check(game.career.choose_equip(choice),"earned immutable equip choice "+str(choice))
	game._setup_stage()
	await frames(3)
func run()->void:
	var game:=load("res://scenes/everest_nextgen_stage.tscn").instantiate() as Node3D
	root.add_child(game)
	await frames(3)
	check(game.state=="LOCKED","fresh career remains locked")
	game.use_profile(profile(),CareerProgress.Mode.CAREER,true)
	check(not game.career.choose_equip(1),"clean career cannot equip mastery powers")
	await equip(game,1)
	check(game.state=="READY" and not game.activate_power(),"time slow ready, cannot consume before release")
	check(game.launch(10.,90.) and game.activate_power(),"actual earned tractor launches and Q consumes time slow")
	check(game.power_spent and is_equal_approx(Engine.time_scale,.35) and not game.activate_power(),"single real slow charge, actual engine scale .35")
	# Let the same live simulation run until the real clock expires.
	for i in 900:
		await physics_frame
		if game.slow_remaining<=0:break
	check(is_equal_approx(game.slow_elapsed,5.) and is_equal_approx(Engine.time_scale,1.),"slow ends at five unscaled seconds, normal time restored")
	# Complete genuine natural release and count each real solver/reward.
	for i in 60000:
		await physics_frame
		if game.state!="RUNNING":break
	var hit_events:=0
	var score:=0
	for ev in game.events:
		if ev.event=="physical_target_hit" and float(ev.data.normal_impulse_ns)>0.:
			hit_events+=1;score+=int(ev.data.base_points)
		if ev.event=="ledger_reward":score+=int(ev.data.points)
	check(hit_events==game.hit_ids.size() and game.stage_score==score and hit_events>0,"natural assisted release conserves actual collision scores")
	check(bool(game.stage_result.get("ability_used",false)) and game.stage_result.get("equip_choice",0)==1,"actual result records used time slow")
	print("NATURAL SLOW ",JSON.stringify({"state":game.state,"score":score,"hits":hit_events,"path_m":game.path_length,"result":game.stage_result}))
	# Controlled failure boundary probe, no score or completion injection.
	await equip(game,1)
	check(game.launch(10.,90.) and game.activate_power(),"second fixture can use earned fresh stage charge")
	game.tire.position=Vector3(3842,game.tire.position.y,0)
	await frames(5)
	check(game.state=="OFF MAP" and Engine.time_scale==1. and game.power_spent and not game.stage_result.get("passed",false),"off-map failure restores engine and preserves spent stage charge")
	await frames(370)
	check(game.state=="READY" and game.power_spent and game.shots_left==4 and game.tire.freeze,"automatic retry does not refill charge or launch")
	check(game.launch(10.,90.) and not game.activate_power(),"second cumulative release cannot use spent ability")
	await equip(game,1)
	game.launch(10.,90.);game.activate_power();game.prepare_navigation_departure(false)
	check(Engine.time_scale==1. and game.career.attempt_serial==-1,"navigation cancels actual attempt and restores time")
	await equip(game,1)
	game.launch(10.,90.);game.activate_power();game._setup_stage()
	check(Engine.time_scale==1. and not game.power_spent and game.state=="READY","explicit stage reset restores time and fresh allowance")
	for choice in [3,4]:
		await equip(game,choice)
		var base:Dictionary=game.spec.duplicate()
		var base_inertia:Vector3=game.tire.inertia
		var factor:=1.65 if choice==3 else .62
		check(game.launch(10.,90.),"actual mutation launch")
		var shape:=game.tire.get_child(0) as CollisionShape3D
		var cylinder:=shape.shape as CylinderShape3D
		check(is_equal_approx(cylinder.radius,float(base.radius)*factor) and is_equal_approx(cylinder.height,float(base.width)*factor) and is_equal_approx(game.tire.mass,float(base.mass)*pow(factor,3.)),"true collision envelope and cubic mass scaling")
		check(game.tire.inertia.is_equal_approx(base_inertia*pow(factor,5.)) and is_equal_approx(game.tire.deformation.radius,cylinder.radius),"annular inertia and deformer match physical size")
		await frames(120)
		check(game.tire.position.is_finite() and game.tire.linear_velocity.is_finite() and game.power_spent,"mutated tire advances actual rigid simulation")
		game.tire.position=Vector3(3842,game.tire.position.y,0)
		await frames(5)
		check(game.state=="OFF MAP" and game.stage_result.get("ability_used",false),"mutation failure records assistance, no unlock")
		await frames(370)
		check(game.state=="READY" and game.power_spent and game.launch(10.,90.) and is_equal_approx(game.tire.mass,float(base.mass)),"next automatic release remains base size, charge still spent")
	await equip(game,7)
	check(game.state=="EQUIP UNAVAILABLE" and not game.launch(10.,90.),"unported special variant not silently discarded or awarded")
	print("EVEREST MASTERY QA %d assertions, %d failures"%[checks,failures])
	quit(failures)
