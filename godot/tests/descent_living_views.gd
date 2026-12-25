extends SceneTree
# Native Forward+ capture. Ready screens use the actual campaign and aim UI;
# the airborne screenshot stages ONLY the tire near a moving flock.
var game: Node3D
var path: String
var contact_only:=false
func _initialize() -> void: call_deferred("run")
func snap(label:String,draws:int=3) -> void:
	RenderingServer.render_loop_enabled=true
	for i in draws:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("CAPTURE ",label," ",im.save_png(path.path_join(label+".png"))," ",im.get_size())
	RenderingServer.render_loop_enabled=false
func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="): path=a.trim_prefix("--capture-dir=")
		if a=="--contact-only": contact_only=true
	if path.is_empty() or DisplayServer.get_name()=="headless": quit(2);return
	DirAccess.make_dir_recursive_absolute(path)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await process_frame
	game.aim_slider.value=70
	game.power_slider.value=12
	game.camera.initialized=false
	await process_frame
	if not contact_only: await snap("01-Ireland-wide-aim")
	game.aim_slider.value=0
	game.camera.manual=DescentCamera.Shot.OVERHEAD
	game.camera.initialized=false
	await process_frame
	if not contact_only: await snap("02-Ireland-overhead")
	game.camera.manual=0
	game.camera.shot_age=99.0
	game.camera.initialized=false
	game.launch()
	await physics_frame
	await physics_frame
	var bird: LivingBird=game.world.birds[0]
	game.tire.position=bird.position-Vector3(1.8,0,0)
	game.last_position=game.tire.position
	game.tire.linear_velocity=bird.velocity+Vector3(16,0,0)
	game.tire.angular_velocity=Vector3(0,0,-28)
	game.camera.initialized=false
	for i in 150:
		await physics_frame
		await process_frame
		if game.aerial_hits>0:
			# Wait for the director's actual blend; no camera/score override.
			for j in 35:
				await physics_frame
				await process_frame
			await snap("03-staged-real-aerial-contact",5)
			print("AERIAL CONTACT ",game.aerial_hits," ",game.last_impulse," Ns")
			quit(0)
			return
	quit(1)
