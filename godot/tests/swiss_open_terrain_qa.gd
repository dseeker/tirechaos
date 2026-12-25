extends SceneTree
var tests:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1
	failed+=int(not ok)
	print(("PASS " if ok else "FAIL ")+label)
func frames(n:int)->void:
	for i in n:await physics_frame
func ray_match(w:SwissTerrain,x:float,z:float)->bool:
	var q:=PhysicsRayQueryParameters3D.create(Vector3(x,3000,z),Vector3(x,-200,z),1)
	var r:=w.get_world_3d().direct_space_state.intersect_ray(q)
	return not r.is_empty() and r.collider.is_in_group(SwissTerrain.COLLISION_GROUP) and absf(r.position.y-w.height(x,z))<.04
func run()->void:
	var w:=SwissTerrain.new()
	root.add_child(w)
	w.build()
	await frames(3)
	var dem=SwissTerrain.DEM
	check(dem.dimensions==Vector2i(1025,1025) and dem.spacing_m==10 and dem.elevation_m.size()==1050625,"surveyed 10.24x10.24km native metre-scale terrain")
	var min_alt:=INF
	var max_alt:=-INF
	for y in dem.elevation_m:
		min_alt=minf(y,min_alt);max_alt=maxf(y,max_alt)
	check(absf(min_alt-962.06177)<.01 and absf(max_alt-2840.7915)<.01,"measured elevation extremes independently sampled")
	var launch:=w.summit_position()
	check(absf(w.altitude_m(launch.y)-2666.4702)<.01 and Vector2(launch.x,launch.z).is_equal_approx(Vector2(-10,10)),"source ridge launch at 2666.47m absolute altitude")
	check(w.coarse.size()==256 and w.fine.size()==9,"256 scenic chunks and 9 exact collision chunks at launch")
	var matches:=0
	for z in range(-500,501,100):
		for x in range(-500,501,100):
			if ray_match(w,x+3.12,z+6.78):matches+=1
	check(matches==121,"121 actual Jolt ray heights align to triangulated source posts: %d/121"%matches)
	var all_edges:=true
	for k in [Vector2i(7,8),Vector2i(6,7),Vector2i(15,15)]:
		var verts:PackedVector3Array=w._coarse_mesh(k).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(65):
			for v in [w._vertex(k,i,0),w._vertex(k,i,64),w._vertex(k,0,i),w._vertex(k,64,i)]:
				all_edges=all_edges and verts.has(v)
	check(all_edges,"exact LOD perimeter registration without skirts")
	var east:=w.local_from_lv95(SwissTerrain.VALLEYS[0].lv95)
	var east_y:=w.height(east.x,east.y)
	var eye:=launch+Vector3.UP*8.0
	var tower:=Vector3(east.x,east_y+18,east.y)
	var clearance:=INF
	for i in range(1,450):
		var p:=eye.lerp(tower,float(i)/450.0)
		clearance=minf(clearance,p.y-w.height(p.x,p.z))
	print("EAST VIEW distance=",eye.distance_to(tower)," church_altitude=",w.altitude_m(tower.y)," minimum_clearance=",clearance)
	check(clearance>0.0 and eye.distance_to(tower)>4000.0,"clear real source line of sight toward east settlement church tower")
	var slopes:=Vector3i.ZERO
	for z in range(-4800,4801,100):
		for x in range(-4800,4801,100):
			var deg:=rad_to_deg(acos(clampf(w.normal_at(x,z).y,-1,1)))
			if deg<15:slopes.x+=1
			elif deg<40:slopes.y+=1
			else:slopes.z+=1
	print("SLOPE COUNTS mellow/moderate/steep=",slopes)
	check(slopes.x>500 and slopes.y>500 and slopes.z>500,"real survey contains flat benches, moderate descents, steep relief")
	for site in SwissTerrain.VALLEYS:
		var p:=w.local_from_lv95(site.lv95)
		w.request_chunks(Vector3(p.x,w.height(p.x,p.y)+1,p.y),Vector3(35,0,25))
		await frames(2)
		check(ray_match(w,p.x+.13,p.y-.23),"streamed exact collision at "+site.name)
	for i in w.ponds.size():
		var site:Dictionary=w.ponds[i];var p:Vector2=site.center;var level:=float(site.level)
		w.request_chunks(Vector3(p.x,level,p.y));await frames(2)
		check(w.water_site_at(p.x,p.y)==i and absf(level-w.height(p.x,p.y)-float(site.depth))<.01 and ray_match(w,p.x,p.y),"authored bounded shallow pond %d exact physical bed at %.2f m absolute"%[i,w.altitude_m(level)])
	check(w.max_resident<=14,"bounded collision residence across opposite valleys")
	check(w.outside_map(Vector3(5281,2000,0)) and not w.outside_map(Vector3(5279,2000,0)),"actual source edge is failure boundary; valley is not forced endpoint")
	print("SWISS OPEN TERRAIN QA %d assertions, %d failures; chunk builds=%d"%[tests,failed,w.total_builds])
	quit(failed)
