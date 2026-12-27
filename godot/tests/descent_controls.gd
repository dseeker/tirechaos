extends SceneTree
const CompactTargets=preload("res://tests/compact_target_contract.gd")
var game: Node3D
var assertions:=0
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	assertions+=1
	if not ok: failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n: int) -> void:
	for i in n: await physics_frame
func key(k: Key) -> void:
	var event:=InputEventKey.new()
	event.keycode=k
	event.pressed=true
	Input.parse_input_event(event)
	await process_frame
	event=InputEventKey.new()
	event.keycode=k
	Input.parse_input_event(event)
	await process_frame
func click(control: Control) -> void:
	var at:=control.get_global_rect().get_center()
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		event.position=at
		event.global_position=at
		root.push_input(event,true)
		await process_frame
func run() -> void:
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	game.practice_mode=true
	await ticks(5)
	for i in 5:
		await key(KEY_1+i)
		check(game.tire_index==i and is_equal_approx(game.tire.mass,float(TireSpec.SPECS[i].mass)),"tire %d selection and mass"%i)
	check(game.aim_preview.visible,"aim preview visible")
	game.power_slider.value=10.5
	game.aim_slider.value=4.0
	check(is_equal_approx(game.speed,10.5) and is_equal_approx(game.aim,deg_to_rad(4.0)),"power and aim controls")
	await key(KEY_1)
	game.power_slider.value=8.0
	game.aim_slider.value=0.0
	await click(game.launch_button)
	await ticks(10)
	check(game.state=="RUNNING" and game.shots==4 and not game.aim_preview.visible,"player launch by UI pointer")
	await key(KEY_P)
	var frozen: Vector3=game.tire.position
	var v: Vector3=game.saved_velocity
	await ticks(24)
	check(game.paused and game.tire.position.distance_to(frozen)<0.02,"pause freezes physical state")
	await key(KEY_P)
	await ticks(4)
	check(not game.paused and game.tire.linear_velocity.dot(v)>0.0,"resume preserves momentum")
	var visited:Dictionary={}
	for i in 9:
		await key(KEY_C)
		visited[game.camera.manual]=true
	check(game.camera.manual==DescentCamera.Shot.DIRECTOR and visited.size()==9 and visited.has(DescentCamera.Shot.FORMATION) and visited.has(DescentCamera.Shot.SKATE) and visited.has(DescentCamera.Shot.DIRECTOR),"actual C cycles all nine unique camera modes including Skate and formation, returning AUTO")
	for expected in DescentCamera.CYCLE_ORDER:check(visited.has(expected),"actual C reaches "+DescentCamera.LABELS[expected])
	await key(KEY_R)
	check(game.state=="READY" and game.stage_score==0 and game.shots==5 and CompactTargets.matches(game.world),"restart clears score and restores original/catalog target IDs")
	await key(KEY_F5)
	check(game.biome==4 and game.state=="READY","snow practice")
	await key(KEY_F4)
	check(game.biome==3 and game.state=="READY","volcano practice")
	# Launch in each tire with normal inputs; each is evaluated on actual slope.
	for i in 5:
		await key(KEY_R)
		await key(KEY_1+i)
		await key(KEY_SPACE)
		await ticks(160)
		check(game.tire.position.is_finite() and game.tire.position.x>MountainWorld.START+2.0,"tire %d moves on caldera"%i)
	print("DESCENT CONTROLS %d assertions, %d failures"%[assertions,failures])
	quit(1 if failures>0 else 0)
