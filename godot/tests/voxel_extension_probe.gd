extends SceneTree
func _initialize()->void:
	call_deferred("run")
func run()->void:
	print("VOXEL_CLASSES ",ClassDB.class_exists("VoxelBuffer")," ",ClassDB.class_exists("VoxelMesherTransvoxel"))
	if not ClassDB.class_exists("VoxelBuffer") or not ClassDB.class_exists("VoxelMesherTransvoxel"):
		quit(1);return
	var b:Object=ClassDB.instantiate("VoxelBuffer")
	b.call("create",32,32,32)
	for z in 32:
		for y in 32:
			for x in 32:
				b.call("set_voxel_f",clampf((Vector3(x,y,z)-Vector3(16,16,16)).length()-8.0,-1.0,1.0),x,y,z,1)
	var m:Object=ClassDB.instantiate("VoxelMesherTransvoxel")
	var mats:Array[Material]=[]
	var mesh:Mesh=m.call("build_mesh",b,mats,{})
	print("PADDING ",m.call("get_minimum_padding")," ",m.call("get_maximum_padding")," AABB ",mesh.get_aabb()," surfaces ",mesh.get_surface_count()," FACES ",mesh.get_faces().size()/3)
	var tool:Object=b.call("get_voxel_tool")
	tool.set("channel",1);tool.set("mode",1)
	tool.call("do_sphere",Vector3(10,16,16),4.0)
	var edited:Mesh=m.call("build_mesh",b,mats,{})
	print("EDIT AABB ",edited.get_aabb()," faces ",edited.get_faces().size()/3)
	quit(0)
