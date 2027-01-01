extends SceneTree
var errors:Array[String]=[]
var checks:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:errors.append(what)
func edge_key(a:Vector3,b:Vector3)->Vector4:
	if a.x>b.x or (a.x==b.x and a.z>b.z):return Vector4(b.x,b.z,a.x,a.z)
	return Vector4(a.x,a.z,b.x,b.z)
func _initialize()->void:
	call_deferred("_run")
func _run()->void:
	var p:=IrishDingleCoherentTerrain.new();p.configure(0);var expect:bool="--expect-wide-vista" in OS.get_cmdline_user_args()
	var owner:=Node3D.new();root.add_child(owner);var wide:=IrishDingleWideVista.new();var loaded:=wide.configure(p)
	check(loaded==expect,"source flag differs")
	if not p.loaded:
		check(not expect,"C source inactive");print(JSON.stringify({"checks":checks,"errors":errors,"c_active":p.loaded}));quit(0 if errors.is_empty() else 1);return
	var bytes:=PackedFloat32Array()
	for x in range(-160,1281,16):
		for z in range(-480,481,16):
			var n:=p.normal_at(x,z);bytes.append_array(PackedFloat32Array([p.height(x,z),p.collision_height(x,z),n.x,n.y,n.z]))
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes.to_byte_array());var receipt:Dictionary={"checks":checks,"physical_digest":h.finish().hex_encode(),"source_height_sha":p.source_height_sha,"source_apron_sha":p.source_apron_sha,"active":loaded}
	if loaded:
		check(wide.install(owner),"mesh install failed");check(IrishDingleWideVista.active(p),"active flag not latched");var r:=p.surveyed_apron_bounds();var expected_edges:Dictionary={};var seen:Dictionary={};var edges_bad:=0;var norm_bad:=0
		for x in range(int(r.position.x),int(r.end.x)+1,8):
			for z in [r.position.y,r.end.y]:expected_edges[Vector2(x,z)]=true
		for z in range(int(r.position.y),int(r.end.y)+1,8):
			for x in [r.position.x,r.end.x]:expected_edges[Vector2(x,z)]=true
		var max_far_error:=0.0;var bad_inner:=0;var source_vertices:=0;var colliders:=0;var boundaries:Dictionary={};var area:=0.0;var bad_faces:=0
		for m in owner.get_children():
			if m is CollisionObject3D:colliders+=1
			if not m is MeshInstance3D:continue
			var ar: Array=m.mesh.surface_get_arrays(0);var vv:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var nn:PackedVector3Array=ar[Mesh.ARRAY_NORMAL]
			var idx:PackedInt32Array=ar[Mesh.ARRAY_INDEX] if ar[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
			var edges:Dictionary={}
			var tris:=idx.size() if not idx.is_empty() else vv.size()
			for k in range(0,tris,3):
				var a:=vv[idx[k] if not idx.is_empty() else k];var b:=vv[idx[k+1] if not idx.is_empty() else k+1];var c:=vv[idx[k+2] if not idx.is_empty() else k+2]
				var cross:=Vector2(b.x-a.x,b.z-a.z).cross(Vector2(c.x-a.x,c.z-a.z));area+=cross*.5
				if cross<=0.0:bad_faces+=1
				for edge in [edge_key(a,b),edge_key(b,c),edge_key(c,a)]:edges[edge]=int(edges.get(edge,0))+1
			for edge in edges:
				if int(edges[edge])==1:boundaries[edge]=int(boundaries.get(edge,0))+1
				elif int(edges[edge])!=2:bad_faces+=1
			for i in vv.size():
				var v:=vv[i];var q:=Vector2(v.x,v.z);var c:=q.clamp(r.position,r.end);var d:=q.distance_to(c)
				if d==0.0:
					if not expected_edges.has(q):bad_inner+=1
					seen[q]=true
					if v.y!=float(Vector3(0,p.surveyed_apron_height(q),0).y):edges_bad+=1
					if nn[i].distance_to(p.surveyed_apron_normal(q))>.00015:norm_bad+=1
				if d>=IrishDingleWideVista.TRANSITION:
					max_far_error=maxf(max_far_error,absf(v.y-float(Vector3(0,wide.source_height_at(q),0).y)));source_vertices+=1
		var unmatched:=0;var inner_edges:=0;var outer_edges:=0;var nonmanifold:=0
		for e:Vector4 in boundaries:
			if int(boundaries[e])==2:continue
			if int(boundaries[e])!=1:nonmanifold+=1;continue
			if e.x==e.z and e.x in [r.position.x,r.end.x] and e.y>=r.position.y and e.w<=r.end.y:inner_edges+=1
			elif e.y==e.w and e.y in [r.position.y,r.end.y] and e.x>=r.position.x and e.z<=r.end.x:inner_edges+=1
			elif (e.x==e.z and e.x in [IrishDingleWideVista.LO.x,IrishDingleWideVista.HI.x]) or (e.y==e.w and e.y in [IrishDingleWideVista.LO.y,IrishDingleWideVista.HI.y]):outer_edges+=1
			else:unmatched+=1
		var expected_area:float=(IrishDingleWideVista.HI-IrishDingleWideVista.LO).x*(IrishDingleWideVista.HI-IrishDingleWideVista.LO).y-r.size.x*r.size.y
		check(area==expected_area and bad_faces==0,"exact projected coverage and clockwise faces")
		check(unmatched==0 and nonmanifold==0 and inner_edges==1494,"no T-junction/nonmanifold across actual mesh tiles")
		var counts:=[0,0,0,0];var texture_bad:=0;var image:=wide.water_class_texture().get_image()
		for x in IrishDingleWideVista.N:
			for z in IrishDingleWideVista.N:
				var q:=IrishDingleWideVista.LO+Vector2(x,z)*IrishDingleWideVista.STEP;var k:=wide.water_class_at(q);counts[k]+=1
				if roundi(image.get_pixel(x,z).r*255.0)!=k:texture_bad+=1
		check(seen.size()==expected_edges.size() and edges_bad==0 and bad_inner==0,"exact old apron edge/missing")
		check(norm_bad==0,"normal seam")
		check(max_far_error==0 and source_vertices>200000,"far raw source offset-only")
		check(colliders==0 and wide.metrics.colliders==0,"no exterior collider")
		check(counts==[177429,84972,768,0] and texture_bad==0,"actual WBM class/texture")
		check(int(wide.metrics.triangles)<600000 and int(wide.metrics.mesh_tiles)>8,"bounded tiled mesh")
		receipt.merge({"exact_old_edges":seen.size(),"expected_edges":expected_edges.size(),"edge_errors":edges_bad,"edge_normal_errors":norm_bad,"bad_inner":bad_inner,"source_only_far_vertices":source_vertices,"far_vertex_error":max_far_error,"water_classes":counts,"water_texture_errors":texture_bad,"mesh_metrics":wide.metrics,"projected_area":area,"expected_area":expected_area,"bad_faces":bad_faces,"inner_edges":inner_edges,"outer_edges":outer_edges,"unmatched_internal_edges":unmatched,"nonmanifold_edges":nonmanifold})
	else:check(owner.get_child_count()==0 and not IrishDingleWideVista.active(p),"off exact no geometry")
	receipt["checks"]=checks;receipt["errors"]=errors;print(JSON.stringify(receipt));quit(0 if errors.is_empty() else 1)
