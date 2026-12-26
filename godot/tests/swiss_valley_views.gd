extends SceneTree
var game:Node3D
var out:=""
func _initialize()->void:call_deferred("run")
func shot(label:String,q:Vector2,offset:Vector3,target:Vector3,fov:float)->void:
	var ground:=Vector3(q.x,game.world.height(q.x,q.y),q.y)
	game.world.request_chunks(ground)
	if is_instance_valid(game.terrain3d_visual):game.terrain3d_visual.sync(ground);game.terrain3d_visual.set_camera(game.director)
	game.landmarks.sync(ground)
	game.landmarks.finish_grass_for_audit()
	var eye:=ground+offset;eye.y=maxf(eye.y,game.world.height(eye.x,eye.z)+1.4)
	game.director.position=eye;game.director.look_at(target);game.director.fov=fov
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("SWISS VALLEY CAPTURE ",label," save=",im.save_png(out.path_join(label+".png"))," subject sample ",ground," altitude ",game.world.altitude_m(ground.y)," camera ",eye," target ",target)
	RenderingServer.render_loop_enabled=false
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):out=arg.trim_prefix("--capture-dir=")
	if out.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	var runtime:=CareerRuntime.new();runtime.read_only=true
	for i in 4:runtime.progress.clean_stars[i]=2;runtime.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	runtime.progress.selected_tire="suv";runtime.selected_id="suv";set_meta("swiss_stage_runtime",runtime)
	game=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game);game.select_release(3)
	for i in 3:await physics_frame
	game.set_process(false);game.set_physics_process(false)
	for c in game.get_children():
		if c is CanvasLayer:c.visible=false
	var village:Vector2=game.world.local_from_lv95(SwissTerrain.VALLEYS[4].lv95)
	var church:=Vector3(village.x,game.world.height(village.x,village.y)+22,village.y)
	await shot("01-bergwinkel-matched",village,Vector3(-70,40,80),church-Vector3.UP*13,57.)
	if "--wide-only" in OS.get_cmdline_user_args():quit();return
	await shot("02-original-authored-church-close",village,Vector3(-15,8,18),church-Vector3.UP*13,57.)
	var best:=INF;var chosen:Dictionary={}
	for k in game.landmarks.tree_sites:
		for site in game.landmarks.tree_sites[k]:
			var q:Vector3=site.p;var d:=Vector2(q.x,q.z).distance_to(village+Vector2(230,110))
			if d<best:best=d;chosen=site
	if chosen.is_empty():quit(3);return
	var p:Vector3=chosen.p;var q:=Vector2(p.x,p.z);p.y=game.world.height(p.x,p.z)
	await shot("03-real-fir-scan-and-meadow",q,Vector3(-12,4,14),p+Vector3.UP*3.1,62.)
	var art:SwissLandmarks=game.landmarks
	if not art.near_lookup.has(chosen.id):quit(4);return
	var index:int=art.near_lookup[chosen.id];var native_tree:=art.near_forest.multimesh.get_instance_transform(index)
	var tree_match:=native_tree.is_equal_approx(art.near_transform_records[index])
	var grass_match:=0
	for i in art.grass_count:grass_match+=int(art.grass_transform_records[i].is_equal_approx(art.grass_batch.multimesh.get_instance_transform(i)))
	print("NATIVE VALLEY ACTUAL READBACK tree=",tree_match," grass=",grass_match,"/",art.grass_count," source LOD/state=",art.art_snapshot())
	if not tree_match or grass_match!=art.grass_count:quit(5);return
	quit()
