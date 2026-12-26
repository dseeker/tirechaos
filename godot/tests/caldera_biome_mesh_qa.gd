extends SceneTree
# Confirm actual imported source LODs, UVs and AABB fidelity.
func _initialize()->void:call_deferred("run")
func asset(id:String)->Mesh:
	var n:Node=load("res://assets/models/"+id+".glb").instantiate()
	var mesh:Mesh=n.find_children("*","MeshInstance3D",true,false)[0].mesh
	n.free();return mesh
func run()->void:
	var full:=asset("caldera_angular_stone")
	var ok:=true
	for item in [["caldera_angular_stone_lod300",300],["caldera_angular_stone_lod120",120]]:
		var mesh:=asset(item[0])
		var tris:=0
		var uv:=0
		for i in mesh.get_surface_count():
			var a:=mesh.surface_get_arrays(i)
			tris+=a[Mesh.ARRAY_INDEX].size()/3
			uv+=a[Mesh.ARRAY_TEX_UV].size()
		var box:=mesh.get_aabb()
		var source:=full.get_aabb()
		var valid:bool=tris>0 and tris<=item[1] and uv>0 and box.position.distance_to(source.position)<.006 and box.end.distance_to(source.end)<.006
		ok=ok and valid
		print("CALDERA MESH ",item[0]," triangles=",tris," uvs=",uv," geometric bounds=",box," valid=",valid)
	quit(0 if ok else 1)
