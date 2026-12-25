extends SceneTree
# Native optical comparison using the actual game world and real fauna model.
# The same inspection camera pose is deliberately held fixed; this is a
# controlled lens study, not a purported natural gameplay release.
var game: Node3D
var capture_dir: String
var orbit_capture:=false
func _initialize() -> void: call_deferred("run")
func ticks(n:int) -> void:
	for i in n: await physics_frame
func snap(label: String) -> void:
	RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("CAPTURE ",label," ",im.save_png(capture_dir.path_join(label+".png"))," ",im.get_size()," LENS ",JSON.stringify(game.camera.lens_snapshot()))
	RenderingServer.render_loop_enabled=false
func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="): capture_dir=a.trim_prefix("--capture-dir=")
		if a=="--orbit": orbit_capture=true
	if capture_dir.is_empty() or DisplayServer.get_name()=="headless": quit(2);return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await ticks(6)
	game.practice_mode=true
	var cow:DescentTarget
	for animal in game.world.wildlife:
		if animal.kind==3:
			cow=animal
			break
	if not is_instance_valid(cow):quit(1);return
	if not orbit_capture:
		# Compare the same camera pose and scene, no grade changes between
		# images, so the difference comes from actual focal length/aperture.
		game.set_process(false)
		game.set_physics_process(false)
		var subject:Vector3=cow.global_position+Vector3.UP*.13
		var aim_dir:Vector3=(cow.global_basis.x*.91+cow.global_basis.z*.38).normalized()
		var camera_pos:=subject+aim_dir*5.7+Vector3.UP*.60
		camera_pos.y=maxf(camera_pos.y,game.world.height(camera_pos.x,camera_pos.z)+1.2)
		game.camera.global_position=camera_pos
		game.camera.look_at(subject)
		game.camera.apply_cinematic_lens(.12,game.world,24.0,9.0,subject,true,"OPTICS_WIDE",true)
		await snap("01-actual-scene-24mm-wide-hyperfocal")
		game.camera.apply_cinematic_lens(.12,game.world,72.0,2.4,subject,false,"OPTICS_DETAIL",true)
		await snap("02-same-pose-72mm-f24-tracked-focus")
		quit(0)
		return
	game._select_tire(1)
	await ticks(6)
	game.power_slider.value=8
	game.launch()
	await ticks(3)
	var pos:Vector3=cow.global_position-Vector3.RIGHT*2.7
	pos.y=game.world.height(pos.x,pos.z)+.89
	game.tire.global_position=pos
	game.tire.linear_velocity=Vector3.RIGHT*14.0
	game.tire.angular_velocity=Vector3(0,0,-17.5)
	for i in 80:
		await ticks(1)
		if cow.broken:break
	if not cow.broken or not game.wildlife_orbit.active:quit(1);return
	while game.wildlife_orbit.active and game.wildlife_orbit.elapsed<1.6:
		await ticks(1)
	await snap("03-staged-real-collision-orbit-detail")
	quit(0)
