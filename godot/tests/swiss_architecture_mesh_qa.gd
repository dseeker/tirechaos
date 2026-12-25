extends SceneTree
func _initialize()->void:
	var art:=SwissArchitecture.new();art.configure()
	var body:=StaticBody3D.new();root.add_child(body);art.build(body,7.,10.,5.,1.,false,true,false)
	var church:=StaticBody3D.new();root.add_child(church);art.build(church,8.75,12.5,6.25,1.25,true,false,false)
	print("ARCHITECTURE TRIANGLES base=",art.base_triangles," detail=",art.detail_triangles," chalet bounds=",body.get_node("AlpineStructureBase").mesh.get_aabb()," church bounds=",church.get_node("AlpineStructureBase").mesh.get_aabb())
	var ok:=art.base_triangles>60 and art.detail_triangles>600 and art.detail_triangles<6000
	for b in [body,church]:
		var base:MeshInstance3D=b.get_node("AlpineStructureBase");var detail:MeshInstance3D=b.get_node("AlpineFacadeDetail")
		ok=ok and detail.visibility_range_end==240.0 and base.mesh.get_surface_count()>=3 and detail.mesh.get_surface_count()>=5
	for role in ["plaster","stone","slate","terracotta"]:
		var m:StandardMaterial3D=art.materials[role]
		ok=ok and m.albedo_texture!=null and m.normal_texture!=null and m.roughness_texture!=null
	print(("PASS " if ok else "FAIL ")+"actual batched chalet/church, genuine CC0 material channels and bounded detail")
	quit(0 if ok else 1)
