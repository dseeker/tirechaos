extends SceneTree
# Natural wide-angle releases and a separately identified local airborne contact.
# No direct score/collision calls and no changes to wildlife positions.
var game: Node3D
var assertions:=0
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok:bool,label:String) -> void:
	assertions+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1
func ticks(n:int) -> void:
	for i in n: await physics_frame
func launch(power:float,heading:float) -> void:
	game.power_slider.value=power
	game.aim_slider.value=heading
	game.launch()
	await ticks(2)
func run() -> void:
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await ticks(4)
	check(game.world.birds.size()==12 and game.world.wildlife.size()>6,"living flock and grazing animals spawn in Ireland")
	var bird: LivingBird=game.world.birds[0]
	var cow: DescentTarget=game.world.wildlife[0]
	var bp:=bird.position
	var wing:=bird.wings[0].rotation
	var clip: float=cow.clip_time
	var old_cow:=cow.position
	var wind: float=game.world.life_clock
	await ticks(55)
	check(bp.distance_to(bird.position)>0.8,"birds fly in real time before release")
	check(wing.distance_to(bird.wings[0].rotation)>0.03,"articulated wing flaps")
	check(is_instance_valid(cow.animal_animation) and absf(cow.clip_time-clip)>0.01,"imported skeletal wildlife animation advances before release")
	check(game.world.life_clock>wind,"wind clock animated in ready state")
	var endpoints: Array[Vector3]=[]
	var scores: Array[int]=[]
	for a in [-70.0,0.0,70.0]:
		game.load_stage(0,true)
		await ticks(3)
		check(game.world.target_count==51,"physical side pockets available %.0f"%a)
		await launch(12,a)
		var init_z: float=game.tire.linear_velocity.z
		check((absf(init_z)>7 and signf(init_z)==signf(a)) if a!=0 else absf(init_z)<0.6,"release respects requested heading %.0f"%a)
		var max_side:=0.0
		for i in 10000:
			await physics_frame
			max_side=maxf(max_side,absf(game.tire.position.z))
			if game.state=="RESULTS": break
		endpoints.append(game.tire.position)
		scores.append(game.stage_score)
		print("WIDE %.0f endpoint %s max side %.1f score %d"%[a,game.tire.position,max_side,game.stage_score])
		check(game.state=="RESULTS","natural wide run terminates %.0f"%a)
		if a!=0: check(max_side>12.0,"wide shot explores flank %.0f"%a)
	check(endpoints[0].distance_to(endpoints[2])>30.0,"opposite wide headings produce divergent paths")
	check(scores.min()!=scores.max(),"wide trajectories earn different points")
	var n0: Vector3=game.world.normal_at(13.0,-11.0)
	var n1: Vector3=game.world.normal_at(13.0,11.0)
	check(absf(n0.z-n1.z)>0.03,"branching hillside produces different lateral slope normals")
	game.load_stage(0,true)
	await ticks(3)
	await launch(9,0)
	bird=game.world.birds[0]
	var initial: Vector3=bird.position
	game.tire.position=initial-Vector3(1.8,0,0)
	game.last_position=game.tire.position
	game.tire.linear_velocity=bird.velocity+Vector3(16,0,0)
	game.tire.angular_velocity=Vector3(0,0,-28)
	for i in 150:
		await physics_frame
		if game.aerial_hits>0: break
	check(game.aerial_hits==1 and bird.struck,"real swept airborne encounter")
	check(game.stage_score>=LivingBird.POINTS and game.impact_count>=1,"airborne collision earns points and combo")
	check(game.last_impact_kind=="AERIAL ENCOUNTER" and game.last_impulse>0.0,"airborne hit has measured impulse HUD")
	check(game.slow_time>0,"airborne hit activates cinematic slow motion")
	var hit_pos:=bird.position
	var count: int=game.aerial_hits
	await ticks(150)
	check(bird.position.distance_to(hit_pos)>0.5 and bird.struck,"bird flies away after contact")
	check(game.aerial_hits==count,"a bird cannot be scored twice")
	if game.state=="RUNNING":
		game._toggle_pause()
		var p:=bird.position
		await ticks(10)
		check(p.is_equal_approx(bird.position),"pause freezes flock simulation")
		game._toggle_pause()
	else:
		check(false,"pause probe had a live run")
	for i in 10000:
		await physics_frame
		if game.state=="RESULTS": break
	check(game.state=="RESULTS","aerial run finishes")
	var end_transform:=bird.transform
	game.start_replay()
	check(game.replaying,"wildlife replay starts")
	game._play_replay(999)
	check(bird.transform.is_equal_approx(end_transform),"replay restores bird transform")
	print("LIVING WORLD QA %d assertions, %d failures"%[assertions,failures])
	quit(1 if failures>0 else 0)
