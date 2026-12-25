extends SceneTree
## Three real frames from one entirely natural legal career launch. The
## normal chase is captured unchanged. Then a fixed diagnostic camera is
## used for a matched before/after pair around the actual Jolt impact.
func _initialize()->void:
	RenderingServer.render_loop_enabled=false
	call_deferred("run")
func save_frame(path:String)->void:
	var was_paused:=paused
	paused=true
	RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	assert(image.save_png(path)==OK)
	print("BASALT NATURAL FRAME ",path," ",image.get_size())
	RenderingServer.render_loop_enabled=false
	paused=was_paused
func run()->void:
	var game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game)
	for i in 4:await physics_frame
	for i in 6:game.career.progress.clean_stars[i]=2 if i<3 else 0
	if not game._career_set_stage(3,CareerProgress.Mode.CAREER):quit(1);return
	for i in 4:await physics_frame
	var body:VoxelSnowOutcrop=game.world.voxel_outcrop
	if not is_instance_valid(body):quit(1);return
	game._select_tire(5);game.slow_enabled=false
	game.aim_slider.value=270.0;game.power_slider.value=game.power_slider.max_value;game.launch()
	var cam:=Camera3D.new();root.add_child(cam);cam.far=8000.0;cam.fov=52.0
	cam.global_position=body.to_global(Vector3(9.2,3.8,-11.5))
	cam.global_position.y=maxf(cam.global_position.y,game.world.surface_fx_height(cam.global_position.x,cam.global_position.z)+2.5)
	cam.look_at(body.global_position+body.global_basis.y*.4)
	var wide_saved:=false
	var before_saved:=false
	var after_saved:=false
	var layers:Array[Node]=game.find_children("*","CanvasLayer",true,false)
	for i in 12000:
		await physics_frame
		var p:Vector3=game.tire.position
		var d:=p.distance_to(body.position)
		if not wide_saved and d<33.0 and game.camera.is_position_in_frustum(body.global_position):
			game.camera.current=true
			await save_frame("/tmp/caldera-voxel-natural-wide.png")
			wide_saved=true
		if not before_saved and d<17.0 and body.edit_state==0:
			cam.current=true
			for layer in layers:layer.visible=false
			await save_frame("/tmp/caldera-voxel-natural-before.png")
			for layer in layers:layer.visible=true
			game.camera.current=true
			before_saved=true
		if body.edit_state>0 and not after_saved:
			# Pause only for actual rendered record; do not reposition the tire.
			print("BASALT NATURAL REAL CONTACT ",body.last_edit," career_hits ",game.career_hits.hits)
			cam.current=true
			for layer in layers:layer.visible=false
			await save_frame("/tmp/caldera-voxel-natural-after.png")
			after_saved=true
			break
		if game.state!="RUNNING" or game.total_path>900.0:break
	print("BASALT NATURAL CAPTURE ",wide_saved," ",before_saved," ",after_saved," path_m=",game.total_path)
	game.queue_free();cam.queue_free();await process_frame
	quit(0 if wide_saved and before_saved and after_saved else 1)
