extends SceneTree
var failures:Array[String]=[]
func check(ok:bool,label:String)->void:
	if not ok:failures.append(label)
func digest(bytes:PackedByteArray)->String:
	var c:=HashingContext.new();c.start(HashingContext.HASH_SHA256);c.update(bytes);return c.finish().hex_encode()
func _initialize()->void:
	var p:=IrishDingleCoherentTerrain.new();p.configure(0)
	var args:=OS.get_cmdline_user_args()
	var selected:bool="--irish-actual-dingle-c-review" in args and not "--no-irish-actual-dingle-c-review" in args and "--irish-actual-dingle-c-visual-normals" in args and not "--no-irish-actual-dingle-c-visual-normals" in args
	check(p.visual_normal_active==selected,"actual source visual normal selection/negative wins")
	if p.loaded:
		var phys:=PackedVector3Array();phys.resize(721*481)
		var max_height_error:=0.
		for i in 721:
			for j in 481:
				var q:=Vector2(-160+i*2,-480+j*2);var k:=i*481+j
				max_height_error=maxf(max_height_error,absf(p.collision_height(q.x,q.y)-p.heights[k]))
				phys[k]=p.normal_at(q.x,q.y)
		check(max_height_error==0.,"all native physical source height exact")
		var edge_count:=0;var exact_edge:=0;var exact_atlas_boundary:=0;var atlas_count:=0;var exact_atlas:=0;var physical_atlas_count:=0;var max_seam_angle:=0.
		for i in 374:
			for j in 375:
				var q:=Vector2(-1376+i*8,-1552+j*8)
				var inside:=q.x>=-160 and q.x<=1280 and q.y>=-480 and q.y<=480
				var edge:=inside and (q.x==-160 or q.x==1280 or q.y==-480 or q.y==480)
				if edge:
					edge_count+=1
					var a:=p.visual_normal_at(q);var b:=p.surveyed_apron_normal(q)
					if a==b:exact_edge+=1
					if a!=b:max_seam_angle=maxf(max_seam_angle,rad_to_deg(acos(clampf(a.dot(b),-1.,1.))))
					if selected and a==p.visual_normal_source.atlas_normal_at(q):exact_atlas_boundary+=1
				if selected:
					var a:=p.visual_normal_source.atlas_normal_at(q);var b:=p.surveyed_apron_normal(q)
					atlas_count+=1
					if inside:physical_atlas_count+=1
					if a==b:exact_atlas+=1
				elif inside:
					check(p.visual_normal_at(q)==p.normal_at(q.x,q.y),"off exact physical render normal")
		check(edge_count==600,"exact shared source 8m boundary count")
		if selected:
			check(exact_edge==600 and exact_atlas_boundary==600,"bit-exact physical render/apron/shared actual native gradient normals")
			check(atlas_count==140250 and exact_atlas==atlas_count,"all actual aligned source gradient visual posts exact")
		# Actual existing mixed-spacing render connector still emits the same
		# geometry and a single canonical visual normal per actual vertex.
		var seam:=RegionalLodSeam.edge_geometry(p,Vector2(-160,-480),Vector2.RIGHT,2,8)
		var mesh:=RegionalLodSeam.mesh(p,seam)
		var v:PackedVector3Array=seam.vertices
		var normals:PackedVector3Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL] if mesh!=null else PackedVector3Array()
		var normal_error:=0.
		for i in v.size():normal_error=maxf(normal_error,normals[i].distance_to(p.visual_normal_at(Vector2(v[i].x,v[i].z))))
		check(v.size()>0 and normal_error<.00015,"actual render connector uses same canonical visual normal")
		print("C_VISUAL_NORMAL_SOURCE ",JSON.stringify({"active":p.visual_normal_active,"source_sha":p.visual_normal_source.source_sha if selected else "","source_height_sha":p.source_height_sha,"source_apron_sha":p.source_apron_sha,"physical_posts":phys.size(),"physical_normal_digest":digest(phys.to_byte_array()),"physical_height_error":max_height_error,"edge_count":edge_count,"exact_edge":exact_edge,"exact_atlas_boundary":exact_atlas_boundary,"atlas_count":atlas_count,"physical_atlas_count":physical_atlas_count,"exact_atlas":exact_atlas,"max_seam_angle_deg":max_seam_angle,"connector_vertices":v.size(),"connector_geometry_sha":digest(v.to_byte_array()),"connector_visual_normal_max_error":normal_error}))
	print("C_VISUAL_NORMAL_GATE ",JSON.stringify({"selected":selected,"failures":failures.size(),"examples":failures.slice(0,8)}))
	quit(0 if failures.is_empty() else 1)
