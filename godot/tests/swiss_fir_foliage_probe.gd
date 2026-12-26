extends SceneTree
func _initialize()->void:
	var obj:Node=load("res://assets/models/alpine_fir.glb").instantiate()
	var mesh:Mesh=obj.find_children("*","MeshInstance3D",true,false)[0].mesh
	for s in mesh.get_surface_count():
		var a:=mesh.surface_get_arrays(s);var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ids:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		print("FIR SOURCE SURFACE ",s," ",mesh.surface_get_name(s)," vertices=",vertices.size()," indices=",ids.size()," tris=",ids.size()/3)
	obj.free();quit()
