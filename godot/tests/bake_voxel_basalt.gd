extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
	if not VoxelOutcropMesher.native_available():quit(1);return
	var initial:=0
	for state in range(5):
		var buffer:Object=VoxelBasaltMesher.create_buffer()
		if state>0:VoxelBasaltMesher.carve(buffer,state)
		var solid:=VoxelOutcropMesher.solid_cells(buffer)
		var mesh:=VoxelOutcropMesher.mesh_unit(buffer,solid)
		if state==0:initial=solid
		if mesh==null or solid<=0 or (state>0 and solid>=initial):quit(1);return
		var path:="res://assets/voxel/basalt_state_%d.res"%state
		var result:=ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)
		print("BASALT BAKE state=",state," solid=",solid," removed=",initial-solid," faces=",mesh.get_faces().size()/3," hash=",VoxelOutcropMesher.geometry_hash(mesh)," result=",result)
		if result!=OK:quit(1);return
	quit(0)
