extends SceneTree
# Offline-only export of exact Godot-imported source mesh positions.
func _initialize()->void:
	var scene:Node=load("res://assets/models/barrel.glb").instantiate()
	var meshes:=scene.find_children("*","MeshInstance3D",true,false)
	if meshes.size()!=1:scene.free();quit(1);return
	var mi:MeshInstance3D=meshes[0]
	if mi.transform!=Transform3D.IDENTITY:scene.free();quit(1);return
	var rows:Array=[];var seen:Dictionary={}
	for v in mi.mesh.get_faces():
		if seen.has(v):continue
		seen[v]=true;rows.append([v.x,v.y,v.z])
	print("BARREL_VERTICES "+JSON.stringify(rows));scene.free();quit()
