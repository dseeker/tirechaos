extends SceneTree
## Real low-normal-impulse grazing contact must not excavate a volcanic arch.
func _initialize()->void:call_deferred("run")
func run()->void:
	var game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	for i in 4:await physics_frame
	var body:VoxelSnowOutcrop=game.world.voxel_outcrop
	if not is_instance_valid(body):quit(1);return
	game.slow_enabled=false;game.launch();await physics_frame
	var excluded:Array[RID]=[]
	for node in game.find_children("*","CollisionObject3D",true,false):
		if node!=body:excluded.append(node.get_rid())
	var a:=body.to_global(Vector3(body.radius_m*1.4,-body.radius_m*.30,0))
	var b:=body.to_global(Vector3(-body.radius_m*1.4,-body.radius_m*.30,0))
	var q:=PhysicsRayQueryParameters3D.create(a,b,1,excluded)
	var hit:=body.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():quit(1);return
	var r:float=game.effective_spec().radius
	var dir:Vector3=-body.global_basis.x
	var start:Vector3=hit.position-dir*(r+.06)
	game.world.sync_region(start,dir*1.2)
	game.tire.global_position=start;game.tire.global_basis=Basis.IDENTITY
	game.tire.linear_velocity=dir*1.2;game.tire.angular_velocity=Vector3.UP.cross(dir).normalized()*1.2/r
	var max_impulse:=0.0
	var max_speed:=0.0
	var contact_frames:=0
	for i in 90:
		await physics_frame
		var impulse:=0.0
		for h in game.tire.surface_manifolds:
			if h.collider==body:
				impulse+=float(h.impulse)
				max_speed=maxf(max_speed,Vector3(h.incoming).length())
		if impulse>0:
			contact_frames+=1
			max_impulse=maxf(max_impulse,impulse)
		if contact_frames>3:break
	var ok:=contact_frames>0 and max_impulse>0.0 and body.edit_state==0 and body.chips.is_empty()
	print("WEAK CALDERA ","PASS" if ok else "FAIL"," actual contact frames=",contact_frames," max_impulse_ns=",max_impulse," incoming_mps=",max_speed," edit_state=",body.edit_state)
	game.queue_free();await process_frame;quit(0 if ok else 1)
