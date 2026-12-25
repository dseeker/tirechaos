extends SceneTree

var lab: Node3D
var failures := 0
var passed := 0
var capture_dir := ""
var visual := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture_dir = arg.trim_prefix("--capture-dir=")
	visual = not capture_dir.is_empty() and DisplayServer.get_name() != "headless"
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS ",label)
	else:
		failures += 1
		push_error("FAIL "+label)
	lab._event("playtest_check",{"name":label,"passed":ok})

func ticks(count: int) -> void:
	for _i in range(count):
		await physics_frame

func key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await process_frame
	ev = InputEventKey.new()
	ev.keycode = code
	ev.pressed = false
	Input.parse_input_event(ev)
	await process_frame

func click(control: Control) -> void:
	var p := control.get_global_rect().get_center()
	# Feed the root viewport using game-space coordinates; this exercises
	# Control hit testing, button callbacks and focus in the actual scene.
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.position = p
	down.global_position = p
	down.pressed = true
	root.push_input(down,true)
	await process_frame
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = p
	up.global_position = p
	up.pressed = false
	root.push_input(up,true)
	await process_frame

func shot(name: String) -> void:
	if not visual:
		return
	RenderingServer.render_loop_enabled = true
	await process_frame
	await RenderingServer.frame_post_draw
	# A second complete frame ensures temporal effects and camera update are present.
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var result := img.save_png(capture_dir.path_join(name+".png"))
	check(result == OK and not img.is_empty(),"capture "+name)
	lab._event("screenshot",{"file":name+".png","width":img.get_width(),"height":img.get_height()})
	RenderingServer.render_loop_enabled = false

func _run() -> void:
	if visual:
		DirAccess.make_dir_recursive_absolute(capture_dir)
		# Offline capture: skip rendering between representative frames.
		RenderingServer.render_loop_enabled = false
	lab = (load("res://scenes/tire_lab.tscn") as PackedScene).instantiate()
	lab.full_course=false # explicitly test the preserved compact physics lesson
	root.add_child(lab)
	await ticks(180)
	check(lab.arena.targets.size()==27,"arena ready")
	check(lab.status_label.text.ends_with("READY"),"initial ready HUD")
	check(lab.arena.targets.all(func(t): return not t.counted),"ready targets stable")
	await shot("01-ready")
	# Slider value changes dispatch their real signal/callback; pointer dragging
	# and dropdown menu interaction are intentionally separate manual QA items.
	var values := {"Launch speed (m/s)":10.0,"Aim (degrees)":2.0,"Hybrid compression":0.16,"Soft stiffness":0.90,"Soft pressure (trial coefficient)":0.35}
	for name in values:
		lab.sliders[name].value = values[name]
	check(is_equal_approx(lab.speed,10.0),"speed slider callback")
	check(is_equal_approx(lab.aim,deg_to_rad(2)),"aim slider callback")
	check(is_equal_approx(lab.compression,0.16),"compression slider callback")
	check(is_equal_approx(lab.stiffness,0.9),"stiffness slider callback")
	check(is_equal_approx(lab.pressure,0.35),"pressure slider callback")
	lab.sliders["Launch speed (m/s)"].value = 9.0
	lab.sliders["Aim (degrees)"].value = 0.0
	lab.sliders["Hybrid compression"].value = 0.10
	lab.sliders["Soft stiffness"].value = 0.85
	lab.sliders["Soft pressure (trial coefficient)"].value = 0.30
	await click(lab.launch_button)
	await ticks(10)
	check(lab.active and lab.tire is RigidBody3D,"launch button through pointer hit test")
	check(lab.launch_button.text.begins_with("RELAUNCH"),"running launch button")
	await ticks(70)
	await shot("02-ramp")
	# Camera and slow motion are tested through injected keyboard input.
	await key(KEY_C)
	check(lab.camera.view==LabCamera.View.CHASE,"C chase mode")
	await ticks(60)
	await shot("03-chase")
	await key(KEY_C)
	check(lab.camera.view==LabCamera.View.OVERHEAD,"C overhead mode")
	await ticks(85)
	await shot("04-overhead")
	await key(KEY_C)
	check(lab.camera.view==LabCamera.View.FORMATION,"C formation drone mode")
	await key(KEY_C)
	check(lab.camera.view==LabCamera.View.DIRECTOR,"C cycles to director")
	await ticks(75)
	check(lab.score>0 and lab.score==lab.knocked*100,"score and target count at impact")
	check(lab.metrics_label.text.contains("%05d  SCORE"%lab.score),"HUD matches actual score")
	await shot("05-impact")
	await key(KEY_P)
	check(lab.slow and is_equal_approx(Engine.time_scale,0.3),"P slow motion enabled")
	await key(KEY_P)
	check(not lab.slow and is_equal_approx(Engine.time_scale,1.0),"P restores normal speed")
	await key(KEY_D)
	check(lab.debug_mesh.visible,"D shows collision overlay")
	await shot("06-debug")
	await key(KEY_D)
	check(not lab.debug_mesh.visible,"D hides overlay")
	await key(KEY_Q)
	check(not lab.quality and not lab.arena.environment.ssr_enabled,"Q low quality")
	await shot("07-low")
	await key(KEY_Q)
	check(lab.quality and lab.arena.environment.ssr_enabled,"Q high quality")
	await click(lab.reset_button)
	await ticks(5)
	check(not lab.active and lab.score==0 and lab.knocked==0,"reset button clears trial")
	for index in 5:
		await key(KEY_1+index)
		check(lab.tire_index==index and lab.select_tire.selected==index,"key selects tire %d"%index)
		await key(KEY_SPACE)
		await ticks(10)
		check(lab.active and lab.tire is RigidBody3D and is_equal_approx(lab.tire.mass,float(TireSpec.SPECS[index].mass)),"launch correct tire %d"%index)
	await key(KEY_R)
	check(not lab.active and lab.score==0,"R resets")
	await key(KEY_1)
	await key(KEY_T)
	check(lab.use_soft and lab.select_mode.selected==1,"T switches to soft model")
	await key(KEY_SPACE)
	await ticks(50)
	check(lab.tire is SoftBody3D and lab.soft_point_count==480,"soft model launches")
	await shot("08-soft")
	await ticks(360)
	check(lab.center.is_finite() and lab.soft_extent.is_finite(),"soft geometry finite")
	await shot("09-soft-after-impact")
	await key(KEY_T)
	check(not lab.use_soft and lab.select_mode.selected==0,"T returns to hybrid")
	await key(KEY_SPACE)
	var attempt: int = lab.attempt
	await key(KEY_SPACE)
	check(lab.active and lab.attempt==attempt+1 and lab.score==0,"Space relaunch starts fresh trial")
	# The previous 25s timer ended a still-rocking tire. Wait for actual
	# physical rest/edge exit with a bounded QA timeout, not a game timer.
	for i in 9000:
		await physics_frame
		if not lab.active:break
	check(not lab.active and lab.run_reason in ["physical_rest","out_of_bounds"],"trial ends only by physical rest or real boundary exit")
	await key(KEY_SPACE)
	check(lab.active and lab.outcome=="RUNNING","launch after completion")
	if visual:
		await key(KEY_F11)
		check(DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN,"F11 fullscreen")
		await key(KEY_F11)
		check(DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED,"F11 restores window")
	check(root.get_visible_rect().encloses(lab.launch_button.get_global_rect()),"launch button fits viewport")
	check(root.get_visible_rect().encloses(lab.metrics_label.get_global_rect()),"metrics fit viewport")
	lab._event("playtest_result",{"passed":passed,"failed":failures})
	lab.queue_free()
	await process_frame
	print("PLAYTEST RESULT: ",passed," passed, ",failures," failed")
	quit(0 if failures==0 else 1)
