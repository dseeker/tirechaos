extends SceneTree
# Native screenshots of the actual physical scene, never conceptual artwork.
var game: TireTrials
var path: String
func _initialize() -> void: call_deferred("_run")
func snap(label:String,at:Vector3,target:Vector3,fov:float=60.0) -> void:
	game.set_process(false)
	game.camera.global_position=at
	game.camera.look_at(target,Vector3.UP)
	game.camera.fov=fov
	RenderingServer.render_loop_enabled=true
	for i in 4:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("CAPTURE ",label," ",im.save_png(path.path_join(label+".png")))
	RenderingServer.render_loop_enabled=false
	game.set_process(true)
func load_mode(scene:String) -> void:
	if is_instance_valid(game):
		root.remove_child(game)
		game.queue_free()
	game=load(scene).instantiate()
	root.add_child(game)
	for i in 3: await physics_frame
func launch(power:float=12.0,heading:float=0.0,offset:float=0.0) -> void:
	game.power_slider.value=power
	game.angle_slider.value=heading
	game.offset_slider.value=offset
	game.launch()
	await physics_frame
func wait_result() -> void:
	for i in 4200:
		await physics_frame
		if game.state==TireTrials.State.RESULT: break
func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):
			path=a.trim_prefix("--capture-dir=")
	if path.is_empty() or DisplayServer.get_name()=="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(path)
	RenderingServer.render_loop_enabled=false
	await load_mode("res://scenes/tire_bowling.tscn")
	await snap("01-bowling-lane",Vector3(-16.5,2.4,3.8),Vector3(-1.5,0.5,0),62)
	await launch()
	for i in 1400:
		await physics_frame
		if game.active_tire.position.x>7.5: break
	await snap("02-bowling-real-contact",Vector3(10.5,2.6,4.0),Vector3(8.0,0.35,0),59)
	await wait_result()
	await snap("03-bowling-strike",Vector3(11,5.1,4.5),Vector3(8.2,0.15,0),52)
	await load_mode("res://scenes/tire_curling.tscn")
	await launch(7.25)
	await wait_result()
	await snap("04-curling-house",Vector3(11.9,5.9,4.6),Vector3(7.8,0.0,0.0),58)
	quit()
