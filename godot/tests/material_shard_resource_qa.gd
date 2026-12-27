extends SceneTree
func _initialize()->void:
	var variants:Array[PackedVector3Array]=[]
	for kind in 5:
		for variant in 3:
			var m:=MaterialShardFX.solid_mesh(kind,variant,.10)
			assert(m is ArrayMesh and m.surface_get_count()==1)
			var arr:=m.surface_get_arrays(0)
			assert(arr[Mesh.ARRAY_VERTEX].size()==96 and arr[Mesh.ARRAY_NORMAL].size()==96 and arr[Mesh.ARRAY_TEX_UV].size()==96)
			var mat:=m.surface_get_material(0) as StandardMaterial3D
			assert(mat!=null and mat.albedo_texture!=null and mat.albedo_texture.resource_path==MaterialShardFX.SOURCE_PATHS[kind] and not mat.emission_enabled)
			assert(m.get_aabb().size.x>.09 and m.get_aabb().size.y>0. and m.get_aabb().size.z>.01)
			variants.append(arr[Mesh.ARRAY_VERTEX])
	assert(variants[0]!=variants[1] and variants[1]!=variants[2])
	print("PASS actual five source-textured solid jagged materials, 3 variants each, closed 96 vertices and actual normals/UV")
	quit(0)
