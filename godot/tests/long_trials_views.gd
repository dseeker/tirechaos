extends SceneTree
# Actual running shots, with genuine Jolt physics advanced while render loop
# is disabled between captures to avoid software-renderer clock distortion.
var game:AdvancedTireTrials
var path:String
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(label:String,at:Vector3,target:Vector3,fov:float)->void:
	game._update_ui();game.set_process(false)
	game.camera.position=at;game.camera.look_at(target);game.camera.fov=fov
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("CAPTURE ",label," distance=",game.course_distance," elapsed=",game.elapsed," kmh=",game.top_speed*3.6," gates=",game.next_checkpoint," save=",im.save_png(path.path_join(label+".png")))
	RenderingServer.render_loop_enabled=false
	game.set_process(true)
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):path=a.trim_prefix("--capture-dir=")
	if path.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(path)
	RenderingServer.render_loop_enabled=false
	for mode in ["speed_demon","dizzy_derby"]:
		if is_instance_valid(game):
			root.remove_child(game);game.queue_free()
		game=load("res://scenes/"+mode+".tscn").instantiate()
		root.add_child(game);await ticks(4)
		game.stage=2;game._build_stage();await ticks(4)
		var p:Vector3=game.ghost.position
		await snap(mode+"-summit",p+Vector3(-5,5,5),p+Vector3(22,-6,0),58)
		game.power_slider.value=9;game.launch();await ticks(2)
		for i in 2600:
			await physics_frame
			if game.state!=AdvancedTireTrials.State.RUNNING:break
			if (mode=="speed_demon" and game.next_checkpoint>=2) or (mode=="dizzy_derby" and game.course_distance>=60):break
		p=game.tire.position
		await snap(mode+"-running",p+Vector3(-3.7,2.1,3.8),p+Vector3(6,-1.7,0),60)
	quit()
