extends SceneTree
var game:Node3D
var out:=""
func _initialize()->void:call_deferred("run")
func shot(label:String,q:Vector2,offset:Vector3,target:Vector3,fov:float)->void:
	var ground:=Vector3(q.x,game.world.height(q.x,q.y),q.y)
	game.world.request_chunks(ground)
	if is_instance_valid(game.terrain3d_visual):game.terrain3d_visual.sync(ground);game.terrain3d_visual.set_camera(game.director)
	game.landmarks.sync(ground);game.landmarks.finish_grass_for_audit()
	var eye:=ground+offset;eye.y=maxf(eye.y,game.world.height(eye.x,eye.z)+1.4)
	game.director.position=eye;game.director.look_at(target);game.director.fov=fov
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image();var ground_dec:SwissVillageGround=game.landmarks.local_ground
	var plant_n:=0;var native_matches:=0
	if is_instance_valid(ground_dec):
		plant_n=ground_dec.plant_samples.size()
		for i in plant_n:
			var root_pos:Vector3=ground_dec.plants.multimesh.get_instance_transform(i)*ground_dec.plant_anchor
			if root_pos.distance_to(ground_dec.plant_samples[i])<.003:native_matches+=1
	print("SWISS SIX VILLAGE CAPTURE ",label," save=",im.save_png(out.path_join(label+".png"))," subject ",ground," camera ",eye," FOV ",fov," ground roots native=",native_matches,"/",plant_n," profiles=",game.landmarks.architecture.profile_counts)
	if plant_n>0 and native_matches!=plant_n:quit(4)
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
	for i in SwissTerrain.VALLEYS.size():
		var v:Dictionary=SwissTerrain.VALLEYS[i]
		var q:Vector2=game.world.local_from_lv95(v.lv95)
		var y:float=game.world.height(q.x,q.y);var normal:Vector3=game.world.normal_at(q.x,q.y)
		var dir:=Vector2(normal.x,normal.z)
		dir=dir.normalized() if dir.length()>.01 else Vector2(.66,-.75).normalized()
		var offset:=Vector3(-dir.x*101.,39.,-dir.y*101.)
		var target:=Vector3(q.x,y+9.,q.y)
		if i==4:offset=Vector3(-70,40,80)
		await shot("%02d-%s-wide"%[i+1,v.name.to_lower()],q,offset,target,57.)
		if i in [2,4]:
			var close_offset:=Vector3(-dir.x*24.,8.5,-dir.y*24.)
			if i==4:close_offset=Vector3(-15,8,18)
			await shot("%02d-%s-close"%[i+1,v.name.to_lower()],q,close_offset,target,57.)
	quit()
