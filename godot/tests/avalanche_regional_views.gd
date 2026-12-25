extends SceneTree
# Native actual map previews and actual 100-tire game pulse, no state injection.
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
	for r in [1,2,3,4]:
		game.select_map(r)
		for i in 100:await physics_frame
		await snap("0%d-%s-plan"%[r,StormRegion.NAMES[r].to_lower().replace(" ","-")])
	game.select_map(1)
	for i in 90:await physics_frame
	game.tire_count=100
	game.pattern=1
	game.begin()
	for i in 9000:
		await physics_frame
		if game.barrels_burst>0:break
	if game.barrels_burst>0:
		for i in 5:await physics_frame
		await snap("05-real-barrel-pulse")
	for i in 9000:
		await physics_frame
		if game.phase=="RESULTS":break
	await snap("06-regional-results")
	print("NATIVE REGIONAL RESULT ",JSON.stringify(game.result))
	quit()
