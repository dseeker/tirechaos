extends SceneTree
## Actual radial Caldera environment, repeatable wide inspection and matched
## near angle around the same real collision. No invented score or image.
func _initialize()->void:call_deferred("run")
func save_frame(path:String)->void:
	RenderingServer.render_loop_enabled=true
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	assert(image.save_png(path)==OK)
	print("BASALT FRAME ",path," ",image.get_size())
	RenderingServer.render_loop_enabled=false
func camera_pose(cam:Camera3D,body:VoxelSnowOutcrop,world:MountainWorld,offset:Vector3,fov:float)->void:
	cam.global_position=body.to_global(offset)
	cam.global_position.y=maxf(cam.global_position.y,world.surface_fx_height(cam.global_position.x,cam.global_position.z)+2.5)
	cam.look_at(body.global_position+body.global_basis.y*.4)
	cam.fov=fov
func run()->void:
	var game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	for i in 4:await physics_frame
	var body:VoxelSnowOutcrop=game.world.voxel_outcrop
	if not is_instance_valid(body):quit(1);return
	game.slow_enabled=false
	var cam:=Camera3D.new();root.add_child(cam);cam.far=8000.0;cam.current=true
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	var r:float=game.effective_spec().radius
	var start:=body.to_global(Vector3(body.radius_m*1.22+r+.18,-body.radius_m*.30,0))
	start.y=maxf(start.y,game.world.surface_fx_height(start.x,start.z)+r+.08)
	var direction:Vector3=-body.global_basis.x
	game.world.sync_region(start,direction*15.0)
	game.tire.global_position=start;game.tire.global_basis=Basis.IDENTITY
	game.tire.freeze=true
	# Settled region tiles, tire at approach point for true scale reference.
	for i in 10:await physics_frame
	camera_pose(cam,body,game.world,Vector3(18,7,-24),55.0)
	await save_frame("/tmp/caldera-voxel-wide.png")
	camera_pose(cam,body,game.world,Vector3(9.2,3.8,-11.5),53.0)
	await save_frame("/tmp/caldera-voxel-before.png")
	game.launch()
	await physics_frame
	game.tire.global_position=start;game.tire.global_basis=Basis.IDENTITY
	game.tire.linear_velocity=direction*15.0
	game.tire.angular_velocity=Vector3.UP.cross(direction).normalized()*15.0/r
	for i in 360:
		await physics_frame
		if body.edit_state>0:break
	for i in 3:await physics_frame
	if body.edit_state==0:print("BASALT CAPTURE CONTACT FAIL");quit(1);return
	print("BASALT CAPTURE CONTACT ",body.last_edit)
	game.tire.linear_velocity=Vector3.ZERO;game.tire.angular_velocity=Vector3.ZERO;game.tire.freeze=true
	await save_frame("/tmp/caldera-voxel-after.png")
	game.queue_free();cam.queue_free();await process_frame;quit(0)
