extends SceneTree
# Bake vanilla ArrayMesh states for the no-extension/Web runtime.
func _initialize()->void:call_deferred("run")
func run()->void:
	if not VoxelOutcropMesher.native_available():
		push_error("Official native Voxel Tools is required to bake.");quit(1);return
	var base_count:=0
	for state in 5:
		var b:=VoxelOutcropMesher.create_buffer()
		if state>0:VoxelOutcropMesher.carve(b,state)
		var count:=VoxelOutcropMesher.solid_cells(b)
		var mesh:=VoxelOutcropMesher.mesh_unit(b,count)
		if state==0:base_count=count
		if mesh==null or mesh.get_faces().size()<60 or (state>0 and count>=base_count):
			push_error("Invalid real native voxel edit state "+str(state));quit(1);return
		var path:=VoxelOutcropMesher.FALLBACK_DIR+"outcrop_state_%d.res"%state
		var status:=ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)
		print("VOXEL BAKE state=",state," solid=",count," removed=",base_count-count," triangles=",mesh.get_faces().size()/3," box=",mesh.get_aabb()," sha256_faces=",VoxelOutcropMesher.geometry_hash(mesh)," file=",status)
		if status!=OK:quit(1);return
	quit(0)
