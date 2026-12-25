extends SceneTree
# Fast native screenshot gallery; actual playable scene, no injected game state.
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var path:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): path=arg.trim_prefix("--capture-dir=")
	if path.is_empty() or DisplayServer.get_name()=="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(path)
	RenderingServer.render_loop_enabled=false
	var game: Node3D=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	game.practice_mode=true
	for b in [0,4,5]:
		game.load_stage(b,true)
		await physics_frame
		await process_frame
		RenderingServer.render_loop_enabled=true
		await process_frame
		await RenderingServer.frame_post_draw
		await process_frame
		await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image()
		var result:=img.save_png(path.path_join("%d-01-summit.png"%b))
		print("CAPTURE ",b," ",result," ",img.get_size())
		if result!=OK: quit(1);return
		RenderingServer.render_loop_enabled=false
	quit(0)
