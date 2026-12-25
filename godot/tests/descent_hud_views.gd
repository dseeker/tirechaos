extends SceneTree
# Real new-campaign launch, two native frames (ready + actual first direct
# collision). Does not stage the tire, alter scores, velocities, or target health.
var path: String
var local_contact:=false
var impact_only:=false
var game: Node3D
func _initialize() -> void: call_deferred("run")
func snap(label: String,draws: int=2) -> void:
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
		if a=="--local-contact": local_contact=true
		if a=="--impact-only": impact_only=true
	if path.is_empty() or DisplayServer.get_name()=="headless": quit(2);return
	DirAccess.make_dir_recursive_absolute(path)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await process_frame
	if not impact_only: await snap("01-new-campaign")
	game.power_slider.value=10
	game.aim_slider.value=0
	game.launch()
	if local_contact:
		# Explicit native contact test: only initial state set near a target.
		# Physics, score, combo, slow-mo, camera and particles are all real.
		await physics_frame
		var x:=0.7
		game.tire.position=Vector3(x,game.world.height(x,0)+0.43,0)
		game.last_x=x
		game.last_position=game.tire.position
		game.tire.linear_velocity=Vector3(10,0,0)
		game.tire.angular_velocity=Vector3(0,0,-25)
		game.camera.initialized=false
	for i in 2200:
		await physics_frame
		await process_frame
		if game.impact_count>0 and game.last_impact_speed>0:
			await snap("02-local-physics-impact" if local_contact else "02-real-impact",5)
			print("IMPACT ",game.last_impact_kind," ",game.last_force_kn," kN estimated, combo ",game.combo," slow ",game.slow_time)
			quit(0)
			return
		if game.state=="RESULTS": break
	quit(1)
