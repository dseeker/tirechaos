extends SceneTree
## Actual rendered stage-one framebuffers at real public launch and physics
## tick. Camera may be a labelled scenic fixture; body state never changed.
var game:AdvancedTireTrials
var path:String
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(label:String,overview:=false)->void:
	game._update_ui();game.set_process(false);paused=true
	var old_transform:=game.camera.transform;var old_fov:=game.camera.fov
	if overview:
		game.camera.position=Vector3(39.0,98.0,18.0);game.camera.look_at(Vector3(65.0,81.0,0.0));game.camera.fov=65.0
	RenderingServer.render_loop_enabled=true
	for i in 4:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image();var p:=game.tire.position if is_instance_valid(game.tire) else game.ghost.position
	print("DERBY CAPTURE ",label," review=",game._derby_varied()," tick=",game.ticks," state=",game.state," tire=",p," eye=",game.camera.position," rot=",game.camera.quaternion," fov=",game.camera.fov," dizzy=",game.dizzy," distance=",game.course_distance," speed=",game.tire.linear_velocity.length()*3.6 if is_instance_valid(game.tire) else 0.0," triangles=",game.physical_course_triangles," save=",im.save_png(path.path_join(label+".png")))
	game.camera.transform=old_transform;game.camera.fov=old_fov
	RenderingServer.render_loop_enabled=false;paused=false;game.set_process(true)
func run()->void:
	path=OS.get_environment("DERBY_REVIEW_CAPTURE_OUT")
	if path.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	print("DERBY RENDERER ",RenderingServer.get_current_rendering_method()," device=",RenderingServer.get_video_adapter_name()," physical=",ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units"))
	game=load("res://scenes/dizzy_derby.tscn").instantiate();root.add_child(game)
	for i in 10:await process_frame
	if not game.choice.recordless() or game.physical_course_triangles<5000:push_error("capture scene lacks physical recordless course");quit(2);return
	await snap("01-launch-aim")
	game.power_slider.value=9;root.gui_release_focus();var e:=InputEventKey.new();e.keycode=KEY_SPACE;e.pressed=true;game._unhandled_key_input(e)
	while game.ticks<1200 and game.state==AdvancedTireTrials.State.RUNNING:await physics_frame
	if game.state!=AdvancedTireTrials.State.RUNNING:push_error("real run stopped before intended capture");quit(3);return
	await snap("02-actual-skate-tick1200")
	await snap("03-actual-overview-tick1200",true)
	while game.ticks<3600 and game.state==AdvancedTireTrials.State.RUNNING:await physics_frame
	if game.state!=AdvancedTireTrials.State.RUNNING:push_error("real run stopped before intended capture");quit(3);return
	await snap("04-actual-skate-tick3600")
	quit()
