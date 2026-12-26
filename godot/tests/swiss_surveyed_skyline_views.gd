extends SceneTree
var game:Node3D
var out:=""
func _initialize()->void:call_deferred("run")
func shot(label:String,q:Vector2,target:Vector3,fov:float)->void:
	var p:=Vector3(q.x,game.world.height(q.x,q.y),q.y)
	game.world.request_chunks(p)
	if is_instance_valid(game.terrain3d_visual):game.terrain3d_visual.sync(p);game.terrain3d_visual.set_camera(game.director)
	game.landmarks.sync(p);game.landmarks.finish_grass_for_audit()
	var eye:=Vector3(q.x,game.world.height(q.x,q.y)+18.,q.y)
	game.director.position=eye;game.director.look_at(target);game.director.fov=fov
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image();print("REAL SKYLINE MATCHED CAPTURE ",label," save=",im.save_png(out.path_join(label+".png"))," eye=",eye," target=",target," fov=",fov," survey_render=",is_instance_valid(game.world.surveyed_skyline))
	RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if out.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(out);RenderingServer.render_loop_enabled=false
	var runtime:=CareerRuntime.new();runtime.read_only=true
	for i in 4:runtime.progress.clean_stars[i]=2;runtime.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	runtime.progress.selected_tire="suv";runtime.selected_id="suv";set_meta("swiss_stage_runtime",runtime)
	game=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game);game.select_release(3)
	for i in 3:await physics_frame
	game.set_process(false);game.set_physics_process(false)
	for c in game.get_children():
		if c is CanvasLayer:c.visible=false
	# Both runs use exact source seated-record target, independent of render
	# flag, so no artificial moving mountains or camera-specific geometry.
	var probe:SwissSurveyedSkyline=game.world.surveyed_skyline
	var owns:=not is_instance_valid(probe)
	if owns:
		probe=SwissSurveyedSkyline.new();probe.configure(game.world.scenic_ring,false)
	var target:=Vector3.ZERO
	for r in probe.geometry_records:target+=r.center+Vector3.UP*(float(r.offset)+6.)
	target/=float(probe.geometry_records.size())
	var q:Vector2=game.world.local_from_lv95(SwissTerrain.VALLEYS[3].lv95)
	await shot("01-talwiese-gameplay-wide",q,target,55.)
	await shot("02-talwiese-real-town-detail",q,target,27.)
	q=game.world.local_from_lv95(SwissTerrain.VALLEYS[4].lv95)
	await shot("03-bergwinkel-real-town-detail",q,target,25.)
	if owns:probe.free()
	quit()
