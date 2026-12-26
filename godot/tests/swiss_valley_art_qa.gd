extends SceneTree
var checks:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func exact_coarse(mesh:Mesh,p:Vector2)->float:
	var a:=mesh.surface_get_arrays(0);var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ids:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	for i in range(0,ids.size(),3):
		var c:=vs[ids[i]];var u:=vs[ids[i+1]]-c;var v:=vs[ids[i+2]]-c
		var d:=p-Vector2(c.x,c.z);var a2:=Vector2(u.x,u.z);var b2:=Vector2(v.x,v.z);var den:=a2.cross(b2)
		if absf(den)<.00001:continue
		var x:=d.cross(b2)/den;var z:=a2.cross(d)/den
		if x>=-.00001 and z>=-.00001 and x+z<=1.00001:return c.y+u.y*x+v.y*z
	return NAN
func run()->void:
	var w:=SwissTerrain.new();root.add_child(w);w.release_m=SwissTerrain.TRUE_SUMMIT_M;w.survey_detail_enabled=true;w.build()
	var l:=SwissLandmarks.new();root.add_child(l);l.configure(w,true)
	check(l.architecture.base_triangles>1000 and l.architecture.detail_triangles>30000 and l.buildings.size()==l.foundation_records.size(),"all actual village/lodge structures use original seated hulls and real batched facade assets")
	check(l.fir_mesh!=null and l.foliage_lod_stats.mature_source and l.near_fir_faces==14282 and l.mid_fir_faces==2520 and l.foliage_lod_stats.near_leaf_triangles==12152 and l.foliage_lod_stats.mid_leaf_triangles==2370,"actual mature Norway spruce retains all authored LOD1 and LOD2 foliage card triangles and exact source geometry")
	var exact:=0;var probe_count:=0
	for k in l.tree_sites:
		if probe_count>=15:break
		if w.fine.has(k):continue
		var site:Dictionary=l.tree_sites[k][0];var o:=w._chunk_origin(k);var q:=Vector2(site.p.x-o.x,site.p.z-o.z)
		var y:=exact_coarse(w.coarse[k].mesh,q)
		var result:=l._coarse_render_height(Vector2(site.p.x,site.p.z),k)
		probe_count+=1;exact+=int(is_finite(y) and absf(y-result)<.002)
	check(exact==probe_count and exact==15,"15 actual distant visual root sites seat exactly on existing coarse rendered source triangles")
	var village:=w.local_from_lv95(SwissTerrain.VALLEYS[4].lv95)
	var best:=INF;var chosen:Dictionary={}
	for k in l.tree_sites:
		for site in l.tree_sites[k]:
			var q:Vector3=site.p;var d:=Vector2(q.x,q.z).distance_to(village+Vector2(230,110))
			if d<best:best=d;chosen=site
	check(not chosen.is_empty(),"actual lower valley stand contains authored physical tree")
	var p:Vector3=chosen.p;w.request_chunks(p);p.y=w.height(p.x,p.z);l.sync(p)
	var before:=l.grass_count;l._grass_step()
	check(l.grass_pending and l.grass_count==before,"source vegetation plan visibly remains prior ring during incremental build")
	l.finish_grass_for_audit()
	await physics_frame;await physics_frame
	var art:=l.art_snapshot();print("VALLEY ART ",art)
	check(is_instance_valid(l.local_paths) and l.local_paths.networks.size()==6 and l.local_paths.segments>40 and l.local_paths.rendered.size()==1,"all six existing fictional villages have local connected real-ground footpath network")
	var road_count:=0;var road_bad:=0
	for road in l.local_paths.rendered.values():
		var a:Array=road.mesh.surface_get_arrays(0)
		for v:Vector3 in a[Mesh.ARRAY_VERTEX]:
			road_count+=1
			if absf(v.y-w.height(v.x,v.z)-.035)>.003:road_bad+=1
	check(road_count>100 and road_bad==0 and l.local_paths.find_children("*","CollisionObject3D",true,false).is_empty(),"footpath render vertices follow exact real terrain, no additional collision hulls")
	var id:String=chosen.id
	check(l.near_lookup.has(id) and l.active_trunks.has(id),"actual licensed near scan enabled at real physical tree, not duplicate proxy")
	if l.near_lookup.has(id) and l.active_trunks.has(id):
		var tr:Transform3D=l.near_transform_records[l.near_lookup[id]]
		if DisplayServer.get_name()!="headless":check(tr.is_equal_approx(l.near_forest.multimesh.get_instance_transform(l.near_lookup[id])),"native GPU instance readback matches actual root submission")
		var anchor:=tr*l.fir_root
		var body:StaticBody3D=l.active_trunks[id]
		print("TREE ANCHOR submitted ",tr," anchor ",anchor," body ",body.position)
		check(anchor.distance_to(body.position)<.02 and absf(body.position.y-w.height(body.position.x,body.position.z))<.002,"measured actual source root transform, actual submitted root equals exact active Jolt surface")
		var ray:=PhysicsRayQueryParameters3D.create(body.position+Vector3.UP*2.,body.position-Vector3.UP*2.,1);ray.exclude=[body.get_rid()]
		var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
		check(not hit.is_empty() and hit.collider.is_in_group(SwissTerrain.COLLISION_GROUP) and absf(hit.position.y-body.position.y)<.03,"actual Jolt terrain ray verifies physical tree root y")
	var k:Vector2i=chosen.tile
	var hidden:=0
	for site in l.tree_sites[k]:hidden+=int(l.near_ids.has(site.id))
	check(l.far_forest[k].multimesh.visible_instance_count==l.tree_sites[k].size()-hidden,"near/mid scan suppresses corresponding original far proxy once")
	check(art.near_fir_count<=SwissLandmarks.NEAR_LIMIT and art.mid_fir_count<=SwissLandmarks.MID_LIMIT and art.grass_count<=SwissLandmarks.GRASS_LIMIT,"bounded actual near/mid/grass draw budgets")
	check(art.peak_grass_build_slices>1 and art.max_grass_slice_ms<art.max_grass_update_ms,"dense grass plan is delivered by actual bounded CPU slices, not one full physics callback")
	var grass_ok:=0;var grass_n:int=l.grass_count
	for i in grass_n:
		var tr:Transform3D=l.grass_transform_records[i]
		var q:Vector3=tr*l.grass_anchor
		if absf(q.y-w.height(q.x,q.z)-.015)<.002 and w.surface_kind(q.x,q.z)=="GRASS" and l._building_clear(Vector2(q.x,q.z)):grass_ok+=1
	check(grass_n>40 and grass_ok==grass_n,"actual submitted meadow scan instances all rooted on physical grass, no building or pond intrusion")
	var rays:=0
	for i in mini(12,grass_n):
		var q:Vector3=l.grass_transform_records[i]*l.grass_anchor
		var ray:=PhysicsRayQueryParameters3D.create(q+Vector3.UP*.15,q-Vector3.UP*.15,1)
		var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and hit.collider.is_in_group(SwissTerrain.COLLISION_GROUP) and absf(hit.position.y-q.y+.015)<.03:rays+=1
	check(rays==12,"12 actual Jolt rays independently verify submitted grass root elevations")
	if DisplayServer.get_name()!="headless":
		var matches:=0
		for i in grass_n:matches+=int(l.grass_transform_records[i].is_equal_approx(l.grass_batch.multimesh.get_instance_transform(i)))
		check(matches==grass_n,"native GPU instance readback matches all submitted grass transforms")
	else:print("HEADLESS NOTE: Godot dummy MultiMesh get_instance_transform returns identity; using exact CPU submissions for placement QA, actual Jolt rays independently verified; native readback gated.")
	var q:=w.summit_position();w.request_chunks(q);l.sync(q);l.finish_grass_for_audit();await physics_frame
	check(l.grass_count==0 and l.near_forest.multimesh.visible_instance_count==0 and not l.near_lookup.has(id) and l.local_paths.rendered.is_empty(),"relocation to true snowy summit clears old valley vegetation with no persistent duplicate")
	print("SWISS VALLEY ART QA ",checks," checks, ",failed," failures");quit(failed)
