extends SceneTree
func _initialize()->void:
	var failed:=0
	for level in [1,2]:
		var data:=SwissMatureSpruce.load_lod(level);print("LOD ",level," ",data)
		if data.is_empty():
			print("FAIL actual source LOD loaded ",level);failed+=1;continue
		print("PASS actual source LOD loaded ",level)
		var m:Mesh=data.mesh;var box:=m.get_aabb()
		print("SOURCE BOUNDS ",box)
		var mesh_ok:bool=data.faces==(14282 if level==1 else 2520) and data.leaf_faces>=1000 and box.position.y>=-.01 and box.size.y>=19. and box.size.y<=22.
		print(("PASS " if mesh_ok else "FAIL ")+"actual mature mesh faces and measured seated bounds "+str(level));failed+=int(not mesh_ok)
		var alpha:=0
		for i in m.get_surface_count():
			var mat:StandardMaterial3D=m.surface_get_material(i)
			print(mat.resource_name," alpha ",mat.transparency)
			if mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:alpha+=1
		print(("PASS " if alpha>0 else "FAIL ")+"actual alpha-cutout foliage material "+str(level));failed+=int(alpha==0)
	print("MATURE QA failures=",failed);quit(failed)
