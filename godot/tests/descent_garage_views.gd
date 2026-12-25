extends SceneTree
# Native UI capture in actual campaign and open practice mode.
var folder: String
var game: Node3D
var ui_only:=false
func _initialize() -> void: call_deferred("run")
func snap(label:String) -> void:
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("CAPTURE ",label," ",im.save_png(folder.path_join(label+".png")))
func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="): folder=a.trim_prefix("--capture-dir=")
		if a=="--ui-only": ui_only=true
	if folder.is_empty() or DisplayServer.get_name()=="headless": quit(2);return
	DirAccess.make_dir_recursive_absolute(folder)
	root.disable_3d=ui_only
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await process_frame
	game.garage_panel.toggle()
	await snap("01-ten-tire-campaign-garage")
	game.garage_panel.hide()
	game.practice_mode=true
	game.load_stage(0,true)
	game._select_tire(TireSpec.Type.ROCKET)
	game.garage_panel.toggle()
	await snap("02-all-ten-practice-garage")
	game.garage_panel.hide()
	if not ui_only: await snap("03-rocket-model")
	quit()
