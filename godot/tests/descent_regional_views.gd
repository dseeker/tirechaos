extends SceneTree
# Actual native stage inspection (not concept art), with fixed camera view
# for repeatable comparison. No simulation or geometry override.
var game:Node3D
var output:String
var stage:=4
var software_qa:=false
func _initialize()->void:call_deferred("run")
func frame()->void:
	await physics_frame
	await process_frame
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--stage="):stage=int(a.trim_prefix("--stage="))
		if a=="--software-qa":software_qa=true
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	if software_qa:root.msaa_3d=Viewport.MSAA_2X
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	game.practice_mode=true
	if game.biome!=stage: game.load_stage(clampi(stage,1,5),true)
	print("REGIONAL STAGE READY ",game.biome)
	if software_qa:
		# Apply auxiliary-pass budget before the initial frame submits GPU work.
		game.world.env.sky.radiance_size=Sky.RADIANCE_SIZE_128
		game.world.env.ssil_enabled=false
		game.world.env.volumetric_fog_enabled=false
		print("REGIONAL SOFTWARE QA: 2x MSAA, SSIL/volumetric fog off, radiance 128")
	game.set_process(false)
	# The inspection pose is a still in the READY state, no synthetic run.
	game.set_physics_process(false)
	# Region cameras are actual inspection cameras facing the playable hillside.
	# Swiss uses an elevated oblique view of the upper and middle ponds; the
	# other stages use a downhill view from near the launch shoulder.
	if stage==4:
		game.camera.position=Vector3(23.0,105.0,-54.0)
		game.camera.look_at(Vector3(89.0,39.0,2.0))
		game.camera.fov=52.0
	elif stage==2:
		game.camera.position=Vector3(-21.0,game.world.height(-21,-10)+13.0,-13.0)
		game.camera.look_at(Vector3(56.0,game.world.height(56,0)+4.0,0.0))
		game.camera.fov=56.0
	elif stage==3:
		game.camera.position=Vector3(-16.0,game.world.height(-16,-12)+14.0,-12.0)
		game.camera.look_at(Vector3(59.0,game.world.height(59,7.0)+3.0,7.0))
		game.camera.fov=58.0
	elif stage==5:
		game.camera.position=Vector3(-19.0,game.world.height(-19,-8)+11.0,-8.0)
		game.camera.look_at(Vector3(66.0,game.world.height(66,0)+4.0,0.0))
		game.camera.fov=60.0
	print("REGIONAL CAMERA READY ",game.camera.position)
	RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
		print("REGIONAL DRAW ",i)
	var im:=root.get_texture().get_image()
	var path:=output.path_join("region-%d-native.png"%stage)
	print("REGIONAL CAPTURE ",path," ",im.save_png(path)," ",im.get_size())
	RenderingServer.render_loop_enabled=false
	quit()
