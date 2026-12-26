extends SceneTree
# Detached actual native Jolt fixture, not a gameplay/release scene.
const FIELD=preload("res://assets/elevation/swiss/swiss_dem_10m.res")
const PATCH=preload("res://scripts/swiss/swiss_source_neighborhood_patch.gd")
const CATALOG_SHA:="7202939827508211bd3bfc5b89b091a091e559706471c4c89ea359f7a2b4c96d"
const ORIGINAL_POSTS_SHA:="25db3d3b378398beb2842ce84d2d422135db7d5030c640b4943791522449e96b"
var passes:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL ")+label)
	if ok:passes+=1
	else:failures+=1
func run()->void:
	var directory:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--source-neighborhood="):directory=arg.trim_prefix("--source-neighborhood=")
	if directory.is_empty():quit(2);return
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(directory.path_join("neighborhood_manifest.json")))
	if not parsed is Dictionary:quit(2);return
	var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256);digest.update(FIELD.elevation_m.to_byte_array())
	check(digest.finish().hex_encode()==ORIGINAL_POSTS_SHA,"exact existing 10m game DEM raw source posts verified")
	var n:=PATCH.new();check(n.configure(FIELD,directory,parsed,CATALOG_SHA),"actual packed source tiles verify, raw shared edges equal, outside base seam preserved")
	if not n.ready:quit(1);return
	var face_total:=0
	var bodies:Array[StaticBody3D]=[]
	for k in n.source:
		var m:=n.build_mesh(k)
		var b:=StaticBody3D.new();b.name="OfficialSource_"+str(k);b.position=Vector3(n.origin(k).x,0,n.origin(k).y);b.collision_layer=1;b.collision_mask=0
		var mi:=MeshInstance3D.new();mi.mesh=m;b.add_child(mi)
		var c:=CollisionShape3D.new();var shape:=m.create_trimesh_shape();c.shape=shape;b.add_child(c);root.add_child(b);bodies.append(b)
		var faces:=shape.get_faces().size()/3
		face_total+=faces
		check(faces==204800 and mi.mesh==m,"actual render mesh / Jolt face count for "+str(k))
	for i in 4:await physics_frame
	var space:=root.world_3d.direct_space_state
	var ray_error:=0.;var normal_dot:=1.;var rays:=0
	for p in [Vector2(3999.81,865.13),Vector2(4000.21,865.13),Vector2(4039.81,880.17),Vector2(4040.21,880.17),Vector2(4159.81,900.12),Vector2(4160.21,900.12),Vector2(3840.21,830.27),Vector2(4319.81,940.12),Vector2(4071.34,959.87)]:
		var y:=n.height(p)
		var query:=PhysicsRayQueryParameters3D.create(Vector3(p.x,y+3,p.y),Vector3(p.x,y-3,p.y),1)
		var hit:Dictionary=space.intersect_ray(query)
		if hit.is_empty():continue
		rays+=1;ray_error=maxf(ray_error,absf(hit.position.y-y));normal_dot=minf(normal_dot,hit.normal.dot(n.normal(p)))
	check(rays==9 and ray_error<.003 and normal_dot>.998,"actual nine Jolt rays cross source-file and active microtile seams, matching height and triangle normal")
	var normal_seam:=0.
	for k in n.meshes:
		if not n.meshes.has(k+Vector2i(1,0)):continue
		var a:PackedVector3Array=n.meshes[k].surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		var b:PackedVector3Array=n.meshes[k+Vector2i(1,0)].surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		for i in PATCH.STRIDE:normal_seam=maxf(normal_seam,a[i*PATCH.STRIDE+PATCH.CELLS].distance_to(b[i*PATCH.STRIDE]))
	check(normal_seam<.00015,"source mesh normals equal across active shared edges")
	var outside:=Vector2(3839.75,865.13)
	check(is_equal_approx(n.height(outside),FIELD.height(outside.x,outside.y)),"outside neighborhood exact existing base query")
	var s:Dictionary=n.snapshot();s["actual_jolt_ray_count"]=rays;s["actual_jolt_ray_error_m"]=ray_error;s["actual_jolt_ray_normal_min_dot"]=normal_dot;s["actual_jolt_face_total"]=face_total;s["actual_shared_render_normal_max_error"]=normal_seam
	print("ACTUAL SWISS SOURCE NEIGHBORHOOD WITNESS ",JSON.stringify(s))
	print("SWISS SOURCE NEIGHBORHOOD QA ",passes,"/",passes+failures)
	for b in bodies:b.queue_free()
	await process_frame
	quit(failures)
