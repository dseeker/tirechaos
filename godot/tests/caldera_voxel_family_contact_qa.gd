extends SceneTree
## Production rugged stage, controlled local real tire contact for each family form.
var bad:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:bad+=1
	print(("PASS " if ok else "FAIL ")+msg)
func ray(body:VoxelSnowOutcrop,a:Vector3,b:Vector3,exclude:Array[RID])->Dictionary:
	var q:=PhysicsRayQueryParameters3D.create(body.to_global(a*body.radius_m),body.to_global(b*body.radius_m),1,exclude)
	return body.get_world_3d().direct_space_state.intersect_ray(q)
func run()->void:
	var game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	for i in 4:await physics_frame
	var variant:=1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--variant="):variant=arg.trim_prefix("--variant=").to_int()
	var body:VoxelSnowOutcrop
	for member in game.world.voxel_outcrops:
		if member.basalt_variant==variant:body=member;break
	check(is_instance_valid(body) and body.volcanic,"actual volcanic stage contains true voxel arch")
	if not is_instance_valid(body):quit(1);return
	check(game.biome==3 and game.world.regional_profile is CalderaRadialRegion and game.world.hazard_count==80,"actual radial stage and existing obstacle count")
	check(str(body.name).begins_with("FixedBoulder_") and body.is_in_group("terrain_obstacle") and body.radius_m>=2.7,"existing rigid obstacle ID and actual family arch")
	check(body.get_meta("lava_clearance_m",0)>18.0 and body.get_meta("seat_normal_y",0)>.80,"dry traversable site and actual terrain seating")
	var native:=VoxelOutcropMesher.native_available() and not "--voxel-fallback" in OS.get_cmdline_user_args()
	check(body.backend==("voxel_tools_native" if native else "baked_voxel_tools_fallback"),"expected backend "+body.backend)
	var before_hash:=VoxelOutcropMesher.geometry_hash(body.unit_mesh)
	check(before_hash==VoxelOutcropMesher.geometry_hash(VoxelBasaltMesher.baked_unit(0,variant)),"base exact native/baked geometry parity")
	if native:
		for sector in range(1,5):
			var b:Object=VoxelBasaltMesher.create_buffer(variant)
			VoxelBasaltMesher.carve(b,sector,variant)
			var m:=VoxelOutcropMesher.mesh_unit(b,VoxelOutcropMesher.solid_cells(b))
			check(VoxelOutcropMesher.geometry_hash(m)==VoxelOutcropMesher.geometry_hash(VoxelBasaltMesher.baked_unit(sector,variant)),"all actual native/baked cut states sector %d"%sector)
	var excluded:Array[RID]=[]
	for node in game.find_children("*","CollisionObject3D",true,false):
		if node!=body:excluded.append(node.get_rid())
	var passage:=ray(body,Vector3(0,-.33,-1),Vector3(0,-.33,1),excluded)
	var roof:=ray(body,Vector3(0,.40,-1),Vector3(0,.40,1),excluded)
	check(passage.is_empty() and roof.get("collider")==body,"real open through-arch and solid roof rays")
	var before_ray:=ray(body,Vector3(1.4,-.30,0),Vector3(-1.4,-.30,0),excluded)
	var ground_q:=Vector2(body.position.x+body.radius_m*3,body.position.z)
	var ground_before:float=game.world.surface_fx_height(ground_q.x,ground_q.y)
	print("BASALT SITE ",body.name," ",body.global_position," basis ",body.global_basis," clearance ",body.get_meta("lava_clearance_m")," radius ",body.radius_m," before ",before_ray.get("position"))
	game.slow_enabled=false
	game.launch()
	await physics_frame
	var r:float=game.effective_spec().radius
	if before_ray.is_empty():quit(1);return
	var start:Vector3=before_ray.position+body.global_basis.x*(r+.65)
	start.y=maxf(start.y,game.world.surface_fx_height(start.x,start.z)+r+.08)
	var direction:Vector3=-body.global_basis.x
	game.world.sync_region(start,direction*15.0)
	game.tire.global_position=start;game.tire.global_basis=Basis.IDENTITY
	game.tire.linear_velocity=direction*15.0
	game.tire.angular_velocity=Vector3.UP.cross(direction).normalized()*15.0/r
	print("APPROACH ",start," velocity ",direction*15.0," mass ",game.tire.mass," radius ",r)
	for i in 360:
		await physics_frame
		if body.edit_state>0:break
	for i in 3:await physics_frame
	print("BASALT CONTACT ",body.last_edit," tire ",game.tire.global_position," fixed_hits ",game.fixed_hit_count)
	check(body.edit_state>0 and body.last_edit.get("impulse_ns",0.0)>=85 and body.last_edit.get("removed_cells",0)>0,"actual Jolt tire impact chips out part of the arch")
	check(before_hash!=VoxelOutcropMesher.geometry_hash(body.unit_mesh) and VoxelOutcropMesher.geometry_hash(body.unit_mesh)==VoxelOutcropMesher.geometry_hash(VoxelBasaltMesher.baked_unit(body.edit_state,variant)),"changed geometry equals deterministic Web fallback")
	var after_ray:=ray(body,Vector3(1.4,-.30,0),Vector3(-1.4,-.30,0),excluded)
	print("BASALT RAY AFTER ",after_ray.get("position"))
	check(not before_ray.is_empty() and (after_ray.is_empty() or body.to_local(after_ray.position).x<body.to_local(before_ray.position).x-body.radius_m*.08),"physical contact ray changes with actual sculpted mesh")
	check(is_equal_approx(ground_before,game.world.surface_fx_height(ground_q.x,ground_q.y)),"regional ground unchanged")
	check(game.fixed_hit_count>0,"existing rigid hit pathway remains active")
	var kinetic:float=.5*float(body.last_edit.get("tire_mass_kg",20))*pow(float(body.last_edit.get("approach_mps",15)),2)
	var real_chips:=body.chips.size()==7
	for chip in body.chips:real_chips=real_chips and chip is RigidBody3D and chip.collision_layer==0 and chip.collision_mask==1 and not chip.freeze and chip.get_child(0) is CollisionShape3D
	check(real_chips and body.debris_energy_j<=kinetic*.025+.01,"seven bounded non-scoring physical spall fragments, energy <=2.5% tire KE")
	var saved:=body.last_edit.duplicate()
	for i in 60:await physics_frame
	check(body.last_edit==saved,"at most one bounded excavation per arch")
	print("CALDERA FAMILY CONTACT variant=",variant," ",checks-bad,"/",checks)
	game.queue_free();await process_frame;quit(0 if bad==0 else 1)
