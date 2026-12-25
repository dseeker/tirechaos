extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
	if not VoxelOutcropMesher.native_available():quit(1);return
	for variant in range(3):
		var initial:=0
		for state in range(5):
			var buffer:Object=VoxelBasaltMesher.create_buffer(variant)
			if state>0:VoxelBasaltMesher.carve(buffer,state,variant)
			var solid:=VoxelOutcropMesher.solid_cells(buffer)
			var mesh:=VoxelOutcropMesher.mesh_unit(buffer,solid)
			if state==0:initial=solid
			if mesh==null or solid<=0 or (state>0 and solid>=initial):quit(1);return
			var hash:=VoxelOutcropMesher.geometry_hash(mesh)
			if variant==0:
				assert(hash==VoxelOutcropMesher.geometry_hash(VoxelBasaltMesher.baked_unit(state,0)))
			else:
				var path:="res://assets/voxel/basalt_variant_%d_state_%d.res"%[variant,state]
				assert(ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)==OK)
			print("BASALT FAMILY BAKE variant=",variant," state=",state," solid=",solid," removed=",initial-solid," faces=",mesh.get_faces().size()/3," hash=",hash)
	quit(0)
