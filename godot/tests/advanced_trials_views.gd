extends SceneTree
# Actual native representative frames. Only camera and rendering state are
# adjusted; the score, physical positions and collisions come from gameplay.
var game:AdvancedTireTrials
var path:String
var polish_only:=false
func _initialize():call_deferred("_run")
func ticks(n:int):
	for i in n:await physics_frame
func load_mode(scene:String):
	if is_instance_valid(game):
		root.remove_child(game);game.queue_free()
	game=load("res://scenes/"+scene+".tscn").instantiate()
	root.add_child(game);await ticks(4)
func fire(p:float,h:float=0.0,loft:float=45.0):
	game.power_slider.value=p;game.angle_slider.value=h;game.extra_slider.value=loft
	game.launch();await ticks(2)
func wait_result():
	for i in 4600:
		await physics_frame
		if game.state!=AdvancedTireTrials.State.RUNNING:break
func snap(label:String,at:Vector3,target:Vector3,fov:float=60.0):
	game._update_ui();game.set_process(false);game.camera.position=at;game.camera.look_at(target);game.camera.fov=fov
	RenderingServer.render_loop_enabled=true
	for i in 4:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("CAPTURE ",label," ",im.save_png(path.path_join(label+".png")))
	RenderingServer.render_loop_enabled=false
	game.set_process(true)
func _run():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):path=a.trim_prefix("--capture-dir=")
		if a=="--polish-only":polish_only=true
	if path.is_empty() or DisplayServer.get_name()=="headless":
		quit(2);return
	DirAccess.make_dir_recursive_absolute(path)
	RenderingServer.render_loop_enabled=false
	if not polish_only:
		await load_mode("dizzy_derby");await fire(9);await ticks(220)
		await snap("01-derby-articulated-dummy",game.tire.position+Vector3(-1.6,1.15,3.8),game.tire.position,47)
		await load_mode("ring_toss");await fire(10.75,0,55);await wait_result()
		await snap("02-ring-over-real-pole",game.pole.position+Vector3(-2.2,2.0,2.5),game.pole.position+Vector3.UP*0.16,42)
	await load_mode("tire_golf");await fire(9);await wait_result()
	await snap("03-golf-green-one-shot",game.goal+Vector3(3.2,3.3,4.3),game.goal+Vector3.UP*0.15,52)
	await load_mode("avalanche_artist");await fire(9)
	for i in 1800:
		await physics_frame
		if game.chain_count>=6:break
	await snap("04-artist-real-domino-cascade",Vector3(5.5,2.9,5.3),Vector3(4.5,0.5,0),58)
	await load_mode("speed_demon");await fire(9)
	for i in 1800:
		await physics_frame
		if game.next_checkpoint>=1:break
	await snap("05-speed-demon-checkpoint",game.tire.position+Vector3(-3.8,2.8,3.4),game.tire.position+Vector3(4.5,-1.0,0),65)
	quit()
