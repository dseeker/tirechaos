extends SceneTree
## Geometry contract is independent of native graphics support: compare
## actual original edge vertices/colliders with the additional render ring.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func run()->void:
	var terrain:=EverestTerrain.new()
	root.add_child(terrain)
	terrain.build()
	var visa:EverestScenicVista=terrain.scenic_vista
	if not is_instance_valid(visa):
		visa=EverestScenicVista.new()
		check(visa.build(EverestTerrain.DEM,terrain.visual_material),"verified source data loads even without opt-in renderer")
		terrain.add_child(visa)
	var dem=EverestTerrain.DEM
	check(terrain.coarse.size()==64 and terrain.fine.size()==9,"original playable scenic and physical streaming counts remain")
	check(visa.seam_posts.size()==1024,"every original 30m perimeter post is attached")
	var geometry_ok:=true
	var min_edge:=INF
	var seam_count:=0
	for child in visa.get_children():
		if not child is MeshInstance3D or child.get_child_count()!=0:
			geometry_ok=false;continue
		var arrays:Array=child.mesh.surface_get_arrays(0)
		var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		for i in range(0,indices.size(),3):
			var a:=points[indices[i]]
			var b:=points[indices[i+1]]
			var c:=points[indices[i+2]]
			var middle:=(a+b+c)/3.0
			if middle.x>-3840.0 and middle.x<3840.0 and middle.z>-1920.0 and middle.z<5760.0:geometry_ok=false
			if (b-a).cross(c-a).length_squared()<.1:geometry_ok=false
		for point in points:
			if point.x==-3840.0 or point.x==3840.0:
				if point.z>=-1920.0 and point.z<=5760.0:
					seam_count+=1
					if absf(point.y-dem.height(point.x,point.z))>.001:geometry_ok=false
			if point.z==-1920.0 or point.z==5760.0:
				if point.x>=-3840.0 and point.x<=3840.0:
					seam_count+=1
					if absf(point.y-dem.height(point.x,point.z))>.001:geometry_ok=false
		min_edge=minf(min_edge,float(child.mesh.get_aabb().size.length()))
	check(geometry_ok and seam_count>=1024 and min_edge>0,"actual renderer triangles and exact seams remain outside playable map; no collider nodes")
	check(visa.tiles<=121 and visa.triangles_total<240000 and visa.vertices_total<130000,"bounded scenic mesh budget")
	check(terrain.outside_map(Vector3(-3841,terrain.height(-3841,0),0)) and not terrain.outside_map(Vector3(-3840,terrain.height(-3840,0),0)) and terrain.outside_map(Vector3(3841,terrain.height(3841,0),0)),"gameplay bounds do not expand into attractive scenic mountains")
	var original_body:StaticBody3D=terrain.fine[terrain.current_key]
	var faces:PackedVector3Array=original_body.get_child(0).shape.get_faces()
	var reference:PackedVector3Array=terrain._fine_mesh(terrain.current_key).create_trimesh_shape().get_faces()
	check(faces==reference and original_body.collision_layer==1,"actual loaded physics triangle array matches original fine mesh exactly")
	print("EVEREST SCENIC VISTA tiles=",visa.tiles," vertices=",visa.vertices_total," triangles=",visa.triangles_total," seam=",visa.seam_posts.size()," checks=",checks," failures=",failures)
	quit(1 if failures else 0)
