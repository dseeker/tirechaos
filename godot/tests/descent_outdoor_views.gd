extends SceneTree
# Native in-scene art inspection. Camera poses are explicit, not mockups.
var game: Node3D
var output: String
var one_photo:=false
var software_qa:=false
func _initialize() -> void: call_deferred("run")
func snap(name:String,draws:int=2)->void:
	RenderingServer.render_loop_enabled=true
	for i in draws:
		await process_frame
		await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	print("OUTDOOR CAPTURE ",name," ", image.save_png(output.path_join(name+".png")))
	RenderingServer.render_loop_enabled=false
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="): output=a.trim_prefix("--capture-dir=")
		if a=="--one-photo": one_photo=true
		if a=="--software-qa": software_qa=true
	if output.is_empty() or DisplayServer.get_name()=="headless": quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	if software_qa: root.msaa_3d=Viewport.MSAA_2X
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	if software_qa:
		# Retain the real world materials, direct lighting, camera and meshes;
		# only reduce costly GPU auxiliary passes for CPU Vulkan inspection.
		game.world.env.sky.radiance_size=Sky.RADIANCE_SIZE_128
		game.world.env.volumetric_fog_enabled=false
		game.world.env.ssil_enabled=false
		print("OUTDOOR SOFTWARE QA: MSAA 2x; volumetric fog/SSIL off, radiance 128")
	await physics_frame
	await process_frame
	game.aim_slider.value=70
	game.power_slider.value=12
	game.camera.initialized=false
	await process_frame
	await snap("01-Ireland-ready-wide")
	if one_photo: quit();return
	game.set_process(false)
	var p:Vector3=game.tire.position
	game.camera.global_position=p+Vector3(-1.7,0.65,2.1)
	game.camera.look_at(p+Vector3(0,0.15,0))
	game.camera.fov=52.0
	await snap("02-Ireland-low-tire")
	quit()
