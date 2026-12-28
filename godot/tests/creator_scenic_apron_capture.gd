extends SceneTree
## Local matched actual framebuffer capture. Not a generated concept image.
## Renderer/device and project physical-light configuration are reported.
var game:ChaosCreator
func _initialize()->void:call_deferred("_run")
func _capture(name:String)->void:
	for i in 8:
		await process_frame
		await RenderingServer.frame_post_draw
	_save_frame(name)
func _save_frame(name:String)->void:
	var image:=root.get_texture().get_image()
	var folder:=OS.get_environment("CREATOR_APRON_CAPTURE_OUT")
	if folder.is_empty():push_error("capture path required");quit(2);return
	var err:=image.save_png(folder.path_join(name+".png"))
	var count:=0
	if is_instance_valid(game.scenic_apron):
		for child in game.scenic_apron.get_children():
			if child is MultiMeshInstance3D:count+=child.multimesh.instance_count
	print("ACTUAL CREATOR CAPTURE ",name," size=",image.get_size()," err=",err," eye=",game.camera.position," rot=",game.camera.quaternion," fov=",game.camera.fov," apron=",is_instance_valid(game.scenic_apron)," trees=",count," tick=",game.tick," tire=",game.tire.position if is_instance_valid(game.tire) else Vector3.ZERO)
	if err!=OK:quit(3)
func _run()->void:
	if DisplayServer.get_name()=="headless":push_error("capture requires rendered display");quit(2);return
	print("CAPTURE RENDERER ",RenderingServer.get_current_rendering_method()," device=",RenderingServer.get_video_adapter_name()," physical=",ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units"))
	game=load("res://scenes/chaos_creator.tscn").instantiate()
	root.add_child(game)
	await _capture("initial-editor")
	var code:=Marshalls.utf8_to_base64(JSON.stringify({"version":1,"drop":15.0,"roughness":0.0,"objects":[{"kind":0,"x":4,"z":0},{"kind":1,"x":10,"z":4},{"kind":2,"x":17,"z":-4},{"kind":3,"x":24,"z":2}]}))
	if not game.decode_layout(code):push_error("actual layout import failed");quit(4);return
	await _capture("edited-field")
	game.heading=0;game.power=12.0
	var space:=InputEventKey.new();space.keycode=KEY_SPACE;space.pressed=true;game._unhandled_input(space)
	for i in 120:
		await process_frame
		if game.tick>=120:break
	if not game.running or game.tick<120:push_error("actual rolling capture failed");quit(5);return
	await RenderingServer.frame_post_draw
	_save_frame("rolling-120")
	game.queue_free()
	await process_frame
	await RenderingServer.frame_post_draw
	quit()
