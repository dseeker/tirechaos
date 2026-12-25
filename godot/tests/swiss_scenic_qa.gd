extends SceneTree
var tests:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func run()->void:
	var w:=SwissTerrain.new();root.add_child(w);w.build()
	var ring:=SwissScenic.new();w.add_child(ring);ring.configure(w,true)
	var dem=SwissScenic.DEM
	check(dem.dimensions==Vector2i(193,193) and dem.spacing_m==160. and dem.elevation_m.size()==37249,"real surrounding 30.72km square low-resolution source, not repeated silhouettes")
	var lo:=INF;var hi:=-INF
	for y in dem.elevation_m:lo=minf(lo,y);hi=maxf(hi,y)
	check(absf(lo-592.91815)<.01 and absf(hi-3052.5466)<.01,"measured surrounding elevations 592.9–3052.5m")
	var exact:=true
	for i in range(1025):
		for p in [Vector2(-4960+i*10,-5280),Vector2(-4960+i*10,4960),Vector2(-4960,-5280+i*10),Vector2(5280,-5280+i*10)]:
			exact=exact and absf(ring.height(p.x,p.y)-w.height(p.x,p.y))<.001
	check(exact,"4100 seam posts exactly align surrounding source and physical survey")
	check(ring.visual_meshes.size()==4 and ring.triangle_count<75000 and ring.triangle_count>65000,"four bounded scenic meshes, fewer than75k added triangles")
	var verts:=0
	for m in ring.visual_meshes:verts+=m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
	check(verts>120000 and verts<145000,"real triangulated terrain geometry exists across all sides")
	await physics_frame
	var q:=PhysicsRayQueryParameters3D.create(Vector3(6000,4000,0),Vector3(6000,-500,0),1)
	check(w.outside_map(Vector3(6000,ring.height(6000,0),0)) and w.get_world_3d().direct_space_state.intersect_ray(q).is_empty(),"scenic ring never adds collision or changes actual physical boundary")
	print("SWISS SCENIC QA %d assertions, %d failures; triangles %d vertices %d"%[tests,failures,ring.triangle_count,verts]);quit(failures)
