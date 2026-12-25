extends SceneTree
# Native screenshots from real scene state, not concept art or injected
# scores. Camera uses the game's own planning orbit and storm tracking.
var game:AvalancheGame
var path:=""
func _initialize()->void:call_deferred("run")
func snap(label:String)->void:
	RenderingServer.render_loop_enabled=true
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("CAPTURE ",label," ",im.save_png(path.path_join(label+".png")))
	RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):path=arg.trim_prefix("--capture-dir=")
	if DisplayServer.get_name()=="headless" or path.is_empty():quit(2);return
	DirAccess.make_dir_recursive_absolute(path)
	RenderingServer.render_loop_enabled=false
	game=load("res://scenes/avalanche.tscn").instantiate()
	root.add_child(game)
	for i in 120:await physics_frame
	await snap("01-storm-planning")
	game.tire_count=100
	game.pattern=1
	game.begin()
	for i in 6000:
		await physics_frame
		if game.phase=="RELEASE" and game.released==100 and game.elapsed>2.0:break
	await snap("02-real-100-tire-dump")
	for i in 6000:
		await physics_frame
		if game.hits>3:break
	await snap("03-real-physical-chain")
	for i in 6000:
		await physics_frame
		if game.phase=="RESULTS":break
	await snap("04-storm-results")
	game.play_highlight()
	if game.replaying:
		for i in 30:await physics_frame
		await snap("05-highlight-playback")
	print("NATIVE RESULTS ",JSON.stringify(game.result))
	quit()
