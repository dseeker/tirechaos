extends SceneTree
# Native orbit director capture. No manual camera, no frozen physics.
var game: Node3D
var capture_dir: String
func _initialize() -> void: call_deferred("run")
func ticks(n: int) -> void:
	for i in n: await physics_frame
func snap(label: String) -> void:
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("CAPTURE ",label," ",im.save_png(capture_dir.path_join(label+".png")))
	RenderingServer.render_loop_enabled=false
func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="): capture_dir=a.trim_prefix("--capture-dir=")
	if capture_dir.is_empty() or DisplayServer.get_name()=="headless": quit(2);return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await ticks(6)
	game.practice_mode=true
	game._select_tire(1)
	await ticks(6)
	var cow: DescentTarget
	for target in game.world.wildlife:
		if target.kind==3:
			cow=target
			break
	if not is_instance_valid(cow): quit(1);return
	game.power_slider.value=8
	game.launch()
	await ticks(3)
	var dir:=Vector3.RIGHT
	var pos:Vector3=cow.global_position-dir*2.7
	pos.y=game.world.height(pos.x,pos.z)+0.89
	game.tire.global_position=pos
	game.tire.linear_velocity=dir*14.0
	game.tire.angular_velocity=Vector3(0,0,-17.5)
	for i in 80:
		await ticks(1)
		if cow.broken: break
	if not cow.broken or not game.wildlife_orbit.active: quit(1);return
	while game.wildlife_orbit.active and game.wildlife_orbit.elapsed<1.6:
		await ticks(1)
	# Automatic impact orbit is still active, animal and tire both moving.
	await snap("monster-cow-live-orbit")
	while game.wildlife_orbit.active:
		await ticks(1)
	print("ORBIT END ",game.wildlife_orbit.elapsed," shot ",game.camera.shot," scale ",Engine.time_scale)
	quit(0 if game.camera.shot==DescentCamera.Shot.CHASE else 1)
