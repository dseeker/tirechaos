extends SceneTree
# Genuine native game planner and naturally simulated Mountain storm frames.
var g:AvalancheGame
var output:=""
func _initialize()->void:call_deferred("run")
func snap(label:String)->void:
	RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("CAPTURE ",label," ",im.save_png(output.path_join(label+".png")))
	RenderingServer.render_loop_enabled=false
func key(k:int)->void:
	var e:=InputEventKey.new();e.keycode=k;e.pressed=true
	g._unhandled_input(e)
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if DisplayServer.get_name()=="headless" or output.is_empty():quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	g=load("res://scenes/avalanche.tscn").instantiate()
	root.add_child(g)
	for i in 3:await physics_frame
	g.select_map(2)
	for i in 10:
		var wheel:=InputEventMouseButton.new()
		wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN;wheel.pressed=true
		g._unhandled_input(wheel)
	for i in 360:await physics_frame
	await snap("01-kilometer-planning-overview")
	key(KEY_2)
	for i in 360:await physics_frame
	await snap("02-physical-mid-valley-planning")
	g.tire_count=100;g.pattern=1
	g.begin()
	var captured_launch:=false
	for i in 72000:
		await physics_frame
		if not captured_launch and g.elapsed>8.0 and g.phase=="RELEASE":
			await snap("03-real-rolling-mountain-storm")
			print("LAUNCH ELAPSED ",g.elapsed," active ",g.active.size())
			captured_launch=true
		if g.hits>=5 and g.phase=="RELEASE":
			await snap("04-real-mountain-demolition")
			print("ACTUAL CONTACT ELAPSED ",g.elapsed," hits ",g.hits," score ",g.score_base)
			break
		if g.phase=="RESULTS":break
	quit(0)
