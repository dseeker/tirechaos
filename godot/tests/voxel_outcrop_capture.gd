extends SceneTree
## Matched real scene frames before and after the same actual solver contact.
func _initialize()->void:call_deferred("run")
func save_frame(path:String)->void:
	RenderingServer.render_loop_enabled=true
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	assert(image.save_png(path)==OK)
	print("VOXEL FRAME ",path," ",image.get_size())
	RenderingServer.render_loop_enabled=false
func run()->void:
	var game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	for i in 4:await physics_frame
	var body:VoxelSnowOutcrop=game.world.voxel_outcrop
	if not is_instance_valid(body):quit(1);return
	game.slow_enabled=false
	# Fixed inspection camera, deliberately identical before and after.
	# Production actual scene and actual physics remain in place.
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.global_position=body.global_position+Vector3(5.2,2.5,-4.8)
	camera.look_at(body.global_position+Vector3.UP*.13)
	camera.fov=52.0;camera.current=true
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	await save_frame("/tmp/voxel-outcrop-before.png")
	game.launch()
	await physics_frame
	var tire_radius:float=game.effective_spec().radius
	var start:=body.global_position+Vector3.RIGHT*(body.radius_m*1.35+tire_radius+.2)+Vector3.UP*body.radius_m*.3
	start.y=maxf(start.y,game.world.height(start.x,start.z)+tire_radius+.08)
	game.tire.global_position=start;game.tire.global_basis=Basis.IDENTITY
	game.tire.linear_velocity=-Vector3.RIGHT*13;game.tire.angular_velocity=Vector3(0,0,13/tire_radius)
	for i in 240:
		await physics_frame
		if body.edit_state>0:break
	for i in 3:await physics_frame
	if body.edit_state==0:print("VOXEL CAPTURE CONTACT FAIL");quit(1);return
	print("VOXEL CAPTURE CONTACT ",body.last_edit)
	game.tire.linear_velocity=Vector3.ZERO;game.tire.angular_velocity=Vector3.ZERO;game.tire.freeze=true
	await save_frame("/tmp/voxel-outcrop-after.png")
	game.queue_free();camera.queue_free();await process_frame
	quit(0)
