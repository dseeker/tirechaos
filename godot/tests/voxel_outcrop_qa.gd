extends SceneTree
var failed:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failed+=1
	print("PASS " if ok else "FAIL ",label)
func ray(body:VoxelSnowOutcrop,a:Vector3,b:Vector3,exclude:Array[RID])->Dictionary:
	var q:=PhysicsRayQueryParameters3D.create(body.to_global(a*body.radius_m),body.to_global(b*body.radius_m),1,exclude)
	return body.get_world_3d().direct_space_state.intersect_ray(q)
func run()->void:
	var game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	for i in 4:await physics_frame
	var body:VoxelSnowOutcrop=game.world.voxel_outcrop
	check(is_instance_valid(body),"actual Swiss stage contains outcrop")
	if not is_instance_valid(body):quit(1);return
	check(game.biome==4 and game.world.hazard_count==31 and body.name=="FixedBoulder_16" and body.is_in_group("terrain_obstacle"),"existing Swiss obstacle identity and count")
	var native:=VoxelOutcropMesher.native_available() and not "--voxel-fallback" in OS.get_cmdline_user_args()
	check(body.backend==("voxel_tools_native" if native else "baked_voxel_tools_fallback"),"expected backend "+body.backend)
	var original:=VoxelOutcropMesher.geometry_hash(body.unit_mesh)
	check(original==VoxelOutcropMesher.geometry_hash(VoxelOutcropMesher.baked_unit(0)),"initial geometry equivalent to baked Web state")
	if native:
		for sector in range(1,5):
			var buffer:Object=VoxelOutcropMesher.create_buffer()
			VoxelOutcropMesher.carve(buffer,sector)
			var mesh:=VoxelOutcropMesher.mesh_unit(buffer,VoxelOutcropMesher.solid_cells(buffer))
			check(VoxelOutcropMesher.geometry_hash(mesh)==VoxelOutcropMesher.geometry_hash(VoxelOutcropMesher.baked_unit(sector)),"native/baked exact geometry sector %d"%sector)
	var excluded:Array[RID]=[]
	for node in game.find_children("*","CollisionObject3D",true,false):
		if node!=body:excluded.append(node.get_rid())
	var tunnel=ray(body,Vector3(.17,-.16,-1.2),Vector3(.17,-.16,1.2),excluded)
	var arch=ray(body,Vector3(.17,.5,-1.2),Vector3(.17,.5,1.2),excluded)
	check(tunnel.is_empty() and arch.get("collider")==body,"true collision tunnel and solid arch")
	var before_ray=ray(body,Vector3(1.5,.20,0),Vector3(-1.5,.20,0),excluded)
	var ground_x:=body.position.x+body.radius_m*3
	var ground_z:=body.position.z
	var ground_before:float=game.world.height(ground_x,ground_z)
	print("OUTCROP ",body.position," radius ",body.radius_m," before ",before_ray.get("position"))
	game.slow_enabled=false
	game.launch()
	await physics_frame
	var tire_radius:float=game.effective_spec().radius
	var start:=body.global_position+Vector3.RIGHT*(body.radius_m*1.35+tire_radius+.2)+Vector3.UP*body.radius_m*.3
	start.y=maxf(start.y,game.world.height(start.x,start.z)+tire_radius+.08)
	game.tire.global_position=start
	game.tire.global_basis=Basis.IDENTITY
	game.tire.linear_velocity=-Vector3.RIGHT*13
	game.tire.angular_velocity=Vector3(0,0,13/tire_radius)
	print("APPROACH ",start," tire radius ",tire_radius," mass ",game.tire.mass)
	for i in 240:
		await physics_frame
		if body.edit_state>0:break
	for i in 3:await physics_frame
	print("CONTACT RESULT ",body.last_edit," tire ",game.tire.global_position," fixed_hits ",game.fixed_hit_count)
	check(body.edit_state>0 and body.last_edit.get("impulse_ns",0.0)>8 and body.last_edit.get("removed_cells",0)>0,"real launched tire causes bounded excavation")
	check(original!=VoxelOutcropMesher.geometry_hash(body.unit_mesh) and VoxelOutcropMesher.geometry_hash(body.unit_mesh)==VoxelOutcropMesher.geometry_hash(VoxelOutcropMesher.baked_unit(body.edit_state)),"changed geometry equals deterministic fallback")
	var after_ray=ray(body,Vector3(1.5,.20,0),Vector3(-1.5,.20,0),excluded)
	print("AFTER RAY ",after_ray.get("position"))
	check(not before_ray.is_empty() and (after_ray.is_empty() or Vector3(after_ray.position).x<Vector3(before_ray.position).x-body.radius_m*.08),"physical notch changes ray contact")
	check(is_equal_approx(ground_before,game.world.height(ground_x,ground_z)),"survey terrain untouched")
	check(game.fixed_hit_count>0,"existing rigid obstacle hit pathway remains active")
	var saved:=body.last_edit.duplicate()
	for i in 30:await physics_frame
	check(body.last_edit==saved,"at most one bounded excavation per outcrop")
	print("VOXEL QA ",checks-failed,"/",checks)
	game.queue_free();await process_frame
	quit(0 if failed==0 else 1)
