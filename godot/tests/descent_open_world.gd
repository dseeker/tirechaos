extends SceneTree
# Test unlocks and terrain behavior independently of the screenshot capture.
# Off-map and boulder probes use explicit local body setups. Launch decisions
# and actual contacts are tested separately, with no synthetic award of score.
var failures:=0
var checks:=0
var game: Node3D
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1
func tick(n: int) -> void:
	for i in n: await physics_frame
func launch(power:float,aim:float) -> void:
	game.power_slider.value=power
	game.aim_slider.value=aim
	game.launch()
	await tick(2)
func run() -> void:
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await tick(4)
	check(game.unlocked==[0],"new campaign begins with Standard only")
	game._select_tire(1)
	check(game.tire_index==0 and game.tire_menu.is_item_disabled(1),"locked Monster cannot be selected")
	check(game.world.hazard_count==3,"gentle first stage has fixed rigid boulders")
	check(game.world.get_tree().get_nodes_in_group("terrain_obstacle").size()==3,"all fixed hazards are actual bodies")
	check(not game.world.outside_map(Vector3(15,20,45)),"no former 21-m side limit")
	check(game.world.outside_map(Vector3(15,20,123)),"physical terrain edge triggers failure")
	check(game.aim_slider.min_value==-180 and game.aim_slider.max_value==180,"wide freely chosen launch heading")
	await launch(10,55)
	check(game.tire.linear_velocity.z>4.0,"angled player launch moves sideways")
	game.tire.position=Vector3(10,game.world.height(10,45)+1.0,45)
	game.tire.linear_velocity=Vector3(1,0,1)
	await tick(4)
	check(game.state=="RUNNING","tire can travel wide on actual terrain")
	game.tire.position=Vector3(10,40,123)
	await tick(4)
	check(game.state=="RESULTS" and game.run_failed,"off-map run genuinely fails")
	game.load_stage(0,true)
	await tick(4)
	await launch(8,0)
	var hit:=false
	for i in 2000:
		await physics_frame
		if game.impact_count>0:
			hit=true
			break
	check(hit and game.last_impact_speed>0.0,"actual target impact generates speed telemetry")
	check(game.last_impulse>0.0 and game.last_force_kn>0.0,"physics-based load estimate and impulse")
	check(game.slow_time>0.0,"real impact triggers automatic cinematic slow motion")
	await tick(160)
	check(game.combo_label.text.contains("COMBO") and game.camera_badge.text.contains("CAMPAIGN"),"live HUD reflects player state")
	for i in 5000:
		await physics_frame
		if game.state=="RESULTS": break
	game.load_stage(3,true)
	await tick(4)
	check(game.world.hazard_count==24,"later stage has more fixed geometry")
	# Probe a real obstacle collision with actual body physics, not a direct callback.
	var rock: StaticBody3D=game.get_tree().get_nodes_in_group("terrain_obstacle")[0]
	await launch(8,0)
	var p:=rock.position
	# Elevated oblique approach is physically accessible on the new
	# irregular flanks; the old horizontal setup could start under terrain.
	game.tire.position=p+Vector3(-1.5,3.8,0)
	game.last_position=game.tire.position
	game.tire.linear_velocity=Vector3(4.5,-10.0,0)
	game.tire.angular_velocity=Vector3(0,0,-25)
	await tick(100)
	check(game.fixed_hit_count>0,"fixed boulder physically collides and deflects tire")
	print("OPEN WORLD QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
