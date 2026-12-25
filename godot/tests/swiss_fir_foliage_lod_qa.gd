extends SceneTree
func _initialize()->void:
	var obj:Node=load("res://assets/models/alpine_fir.glb").instantiate()
	var mesh:Mesh=obj.find_children("*","MeshInstance3D",true,false)[0].mesh
	var desktop:=SwissFirFoliageLOD.create(mesh,false)
	var compat:=SwissFirFoliageLOD.create(mesh,true)
	var web:=SwissFirFoliageLOD.create(mesh,true,true)
	var ok:=not desktop.is_empty() and not compat.is_empty()
	if ok:
		for lod in [desktop,compat]:
			var print_stats:Dictionary=lod.duplicate();print_stats.erase("near");print_stats.erase("mid");print("ACTUAL SOURCE FOLIAGE LOD ",print_stats)
			ok=ok and lod.near_leaf_triangles>15000 and lod.near_leaf_triangles<45000 and lod.mid_leaf_triangles>5000 and lod.mid_leaf_triangles<20000 and lod.silhouette_bins>300
			ok=ok and lod.near.surface_get_material(2)==mesh.surface_get_material(2) and lod.mid.surface_get_material(2)==mesh.surface_get_material(2)
			ok=ok and lod.near.get_aabb().size.y>mesh.get_aabb().size.y*.96 and lod.mid.get_aabb().size.x>mesh.get_aabb().size.x*.90
	var web_stats:Dictionary=web.duplicate();web_stats.erase("near");web_stats.erase("mid");print("ACTUAL SOURCE CONSERVATIVE WEB FOLIAGE BUDGET ",web_stats)
	ok=ok and web.near_leaf_triangles>9000 and web.near_leaf_triangles<compat.near_leaf_triangles and web.mid_leaf_triangles>3500 and web.mid_leaf_triangles<compat.mid_leaf_triangles
	obj.free()
	print(("PASS " if ok else "FAIL ")+"whole actual photographed needle islands and original material retained with bounded near/mid coverage")
	quit(0 if ok else 1)
