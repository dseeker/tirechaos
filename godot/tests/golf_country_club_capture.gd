extends SceneTree
## Local matched actual framebuffer capture. Direct real Golf scene, with
## real first-hole Space shot and explicit recordless chapter fixtures.
var game:AdvancedTireTrials
func _initialize()->void:call_deferred("_run")
func save_frame(name:String)->void:
	var image:=root.get_texture().get_image()
	var output:=OS.get_environment("GOLF_COUNTRY_CLUB_CAPTURE_OUT")
	if output.is_empty():push_error("capture path required");quit(2);return
	var error:=image.save_png(output.path_join(name+".png"))
	var scenic:=game.world_node.get_node_or_null(GolfCountryClub.NODE_NAME);var trees:=0
	if is_instance_valid(scenic):
		for child in scenic.get_children():
			if child is MultiMeshInstance3D:trees+=child.multimesh.instance_count
	print("ACTUAL GOLF CAPTURE ",name," size=",image.get_size()," err=",error," stage=",game.stage+1," eye=",game.camera.position," rot=",game.camera.quaternion," fov=",game.camera.fov," scenic=",is_instance_valid(scenic)," trees=",trees," tick=",game.ticks," tire=",game.tire.position if is_instance_valid(game.tire) else Vector3.ZERO," goal=",game.goal," radius=",game.goal_radius," strokes=",game.hole_strokes," score=",game.score)
	if error!=OK:quit(3)
func frame(name:String)->void:
	for i in 12:
		await process_frame
		await RenderingServer.frame_post_draw
	save_frame(name)
func _run()->void:
	if DisplayServer.get_name()=="headless":push_error("capture requires rendered display");quit(2);return
	print("CAPTURE RENDERER ",RenderingServer.get_current_rendering_method()," device=",RenderingServer.get_video_adapter_name()," physical=",ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units"))
	game=load("res://scenes/tire_golf.tscn").instantiate();root.add_child(game)
	if not game.choice.recordless():push_error("explicit capture-mode required");quit(2);return
	await frame("hole01-aim")
	game.angle_slider.value=rad_to_deg(atan2(game.goal.z-game.lie.z,game.goal.x-game.lie.x));game.power_slider.value=9.0;root.gui_release_focus()
	var space:=InputEventKey.new();space.keycode=KEY_SPACE;space.pressed=true;game._unhandled_key_input(space)
	for i in 120:
		await process_frame
		if game.ticks>=120:break
	if game.state!=AdvancedTireTrials.State.RUNNING or game.ticks<120:push_error("real rolling capture failed");quit(5);return
	await RenderingServer.frame_post_draw;save_frame("hole01-rolling-120")
	for i in 700:
		await process_frame
		if game.state==AdvancedTireTrials.State.RESULT:break
	if game.state!=AdvancedTireTrials.State.RESULT or not game.last_result.reached:push_error("expected actual real first-hole green");quit(5);return
	# Actual legitimate stage scenes for visual chapter review; not fake
	# completed holes or a claim that the fixture played the whole course.
	game.stage=7;game._build_stage();await frame("hole08-heathland-aim")
	game.stage=17;game._build_stage();await frame("hole18-upland-aim")
	game.queue_free();await process_frame;await RenderingServer.frame_post_draw;quit()
