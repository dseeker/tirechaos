extends SceneTree
var game: Node3D
var path: String
var rut_only:=false
func _initialize() -> void: call_deferred("run")
func snap(label: String,position:Vector3,focus:Vector3,fov:float=52.0) -> void:
	game.camera.global_position=position
	game.camera.look_at(focus)
	game.camera.fov=fov
	RenderingServer.render_loop_enabled=true
	for i in 4:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("CAPTURE ",label," ",im.save_png(path.path_join(label+".png")))
	RenderingServer.render_loop_enabled=false
func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="): path=a.trim_prefix("--capture-dir=")
		if a=="--rut-only": rut_only=true
	if path.is_empty() or DisplayServer.get_name()=="headless": quit(2);return
	DirAccess.make_dir_recursive_absolute(path)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await process_frame
	game.set_process(false)
	var p:Vector3=game.tire.position
	if not rut_only: await snap("01-hollow-tire",p+Vector3(-0.88,0.42,1.42),p,46)
	var cow: DescentTarget
	for t in game.world.wildlife:
		if t.kind==3:
			cow=t
			break
	if is_instance_valid(cow) and not rut_only:
		p=cow.position
		var forward:=cow.global_basis.z
		await snap("02-animated-cow",p+forward*2.7+cow.global_basis.x*3.2+Vector3.UP*0.9,p+Vector3.UP*0.23,49)
	game.power_slider.value=8
	game.launch()
	for i in 160: await physics_frame
	p=game.tire.position
	if not rut_only: await snap("03-tread-marks",p+Vector3(-4,3.8,2.4),p-Vector3(2,0,0),58)
	# Explicit staged landing so the harder imprint is visually testable.
	var x:=10.0
	var z:=18.0
	game.tire.position=Vector3(x,game.world.height(x,z)+6,z)
	game.tire.linear_velocity=Vector3(3,-12,0)
	game.tire.angular_velocity=Vector3(0,0,-12)
	var before:float=game.world.trail.run_peak
	for i in 180:
		await physics_frame
		if game.world.trail.run_peak>maxf(before,0.6): break
	print("LANDING MARK ",game.world.trail.run_peak)
	p=game.tire.position
	game._update_hud()
	await snap("04-hard-landing-rut",p+Vector3(-1.7,1.7,1.3),p-Vector3(0.5,0.25,0),46)
	quit()
