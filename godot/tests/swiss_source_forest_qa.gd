extends SceneTree
## Candidate focused test: actual imported source LODs and one real Swiss
## terrain collision tile with synthetic deterministic site fixture. Does
## not build the complete valley or claim native visual acceptance.
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
	if ok:passed+=1;print("PASS ",label)
	else:failed+=1;push_error("FAIL "+label)
func _initialize()->void:call_deferred("_run")

func _run()->void:
	check(SwissSourceForest.allowed(PackedStringArray(["--swiss-forest-lookdev"])) and not SwissSourceForest.allowed(PackedStringArray([])) and not SwissSourceForest.allowed(PackedStringArray(["--swiss-forest-lookdev","--no-swiss-forest-lookdev"])),"explicit desktop source lookdev and opt-out")
	var near:=SwissMatureSpruce.load_lod(1);var mid:=SwissMatureSpruce.load_lod(2)
	var palette:=SwissSourceForest.create(near,mid)
	check(palette.size()==2,"actual licensed spruce and pine source palette loaded")
	if palette.size()!=2:quit(1);return
	var expected:=[[14282,2520],[11450,1942]]
	for i in palette.size():
		var pair:Dictionary=palette[i];var role:String=pair.species
		var nm:Mesh=pair.near;var mm:Mesh=pair.mid;var fm:Mesh=pair.far
		check(nm.get_faces().size()/3==expected[i][0] and mm.get_faces().size()/3==expected[i][1] and fm.get_faces().size()/3==2,role+" keeps actual source LOD triangle counts and two-triangle far source view")
		var nmb:=nm.get_aabb();var mmb:=mm.get_aabb()
		check(absf(nmb.position.y)<.002 and absf(mmb.position.y)<.002 and absf(nmb.size.y-1.)<.003 and absf(mmb.size.y-1.)<.003,role+" actual source wood root and canonical height match")
		var mips:=0
		for source:Mesh in [nm,mm]:
			var foliage:=0
			for surface in source.get_surface_count():
				var a:=source.surface_get_arrays(surface)
				var mat:=source.surface_get_material(surface) as StandardMaterial3D
				if mat!=null and mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
					foliage+=1
					if mat.vertex_color_use_as_albedo and not mat.vertex_color_is_srgb and a[Mesh.ARRAY_COLOR]!=null and mat.albedo_texture!=null and mat.normal_texture!=null and mat.albedo_color.is_equal_approx(SwissSourceForest.TINTS[i]) and absf(mat.alpha_scissor_threshold-SwissSourceForest.CUTOFFS[i])<.001:mips+=1
			check(foliage>0,role+" real source alpha geometry stays intact")
		check(mips>=2,role+" actual source PBR, vertex-color and calibrated alpha retained at both tiers")
		var info:Dictionary=pair.info
		var source_path:="res://assets/models/"+str(info.source)
		check(FileAccess.get_sha256(source_path)==str(info.source_sha256),role+" exact original converted CC0 source SHA")
		var mat:=fm.surface_get_material(0) as ShaderMaterial
		var alb:=mat.get_shader_parameter("source_albedo") as Texture2D
		var normals:=mat.get_shader_parameter("source_object_normal") as Texture2D
		check(alb!=null and normals!=null and alb.get_size()==Vector2(768,768) and normals.get_size()==Vector2(768,768),role+" actual imported two source-raster 8x4 view maps")
		check(FileAccess.get_sha256(SwissSourceForest.FOLDER+str(info.albedo_file))==str(info.albedo_sha256) and FileAccess.get_sha256(SwissSourceForest.FOLDER+str(info.normal_file))==str(info.normal_sha256),role+" exact verified source-raster PNG hashes")
		var coverage_ok:=true
		for view in info.views:
			coverage_ok=coverage_ok and float(view.alpha_coverage)>.015 and float(view.alpha_coverage)<.85 and float(view.normal_length_p05_solid)>.985
		check(info.views.size()==32 and coverage_ok,role+" complete nonempty real azimuth/elevation data with validated source normals")

	var sample:={"id":"HABITAT-FIXTURE","p":Vector3.ZERO,"height":14.0,"radius":.266,"yaw":.9,"width":.72}
	var counts:=[0,0];var deterministic:=true;var upper_ok:=true
	for x in range(-8,9):
		for z in range(-8,9):
			sample.p=Vector3(x*180.,0.,z*180.)
			var prior:=sample.duplicate(true)
			var i:=SwissSourceForest.species_for(sample,1400.,Vector3(.1,.94,.33).normalized())
			counts[i]+=1
			deterministic=deterministic and SwissSourceForest.species_for(sample,1400.,Vector3(.1,.94,.33).normalized())==i and sample==prior
			upper_ok=upper_ok and SwissSourceForest.species_for(sample,2050.,Vector3.UP)==0
	check(deterministic and upper_ok and counts[0]>counts[1] and counts[1]>20,"coherent stable lower stand mixture without site mutation; spruce higher")
	var pose:=SwissSourceForest.pose(sample,123.0)
	check(absf(pose.origin.y-123.)<.0001 and absf(pose.basis.get_scale().y-14.)<.0001 and is_equal_approx(float(sample.radius),.266),"same true site metric height and physical radius across all visual tiers")

	# Exact real single terrain source tile; the tree sites themselves are
	# controlled fixture records solely for testing the production stream.
	var w:=SwissTerrain.new();root.add_child(w)
	var chosen:=Vector2i(-1,-1)
	for z in SwissTerrain.CHUNKS:
		for x in SwissTerrain.CHUNKS:
			var k:=Vector2i(x,z);var o:=w._chunk_origin(k)
			var p:=Vector2(o.x+320.0,o.z+320.0);var h:=w.absolute_elevation(p.x,p.y)
			if h>1200. and h<1780. and w.normal_at(p.x,p.y).y>.96:chosen=k;break
		if chosen.x>=0:break
	check(chosen.x>=0,"actual Swiss moderate valley terrain tile selected for fixture")
	if chosen.x<0:quit(1);return
	var origin:=w._chunk_origin(chosen)
	var focus:=origin+Vector3(320.,0.,320.)
	focus.y=w.height(focus.x,focus.z)
	var floor:=StaticBody3D.new();floor.collision_layer=1;floor.collision_mask=0;floor.add_to_group(SwissTerrain.COLLISION_GROUP)
	var shape:=CollisionShape3D.new();shape.shape=w._fine_mesh(chosen).create_trimesh_shape();floor.add_child(shape)
	w.add_child(floor);floor.position=origin;w.fine[chosen]=floor
	var l:=SwissLandmarks.new();l.world=w;l.source_forest_lookdev=true;l.source_forest_palette=palette;l.show_visual=true
	root.add_child(l)
	l.near_forest=l._bounded_batch("QA_SpruceNear",palette[0].near,SwissLandmarks.NEAR_LIMIT)
	l.mid_forest=l._bounded_batch("QA_SpruceMid",palette[0].mid,SwissLandmarks.MID_LIMIT)
	l.source_near_batches.append(l.near_forest);l.source_near_batches.append(l._bounded_batch("QA_PineNear",palette[1].near,SwissLandmarks.NEAR_LIMIT))
	l.source_mid_batches.append(l.mid_forest);l.source_mid_batches.append(l._bounded_batch("QA_PineMid",palette[1].mid,SwissLandmarks.MID_LIMIT))
	l.near_trunks_visual=l._bounded_batch("QA_ActualPhysicalTrunk",CylinderMesh.new(),SwissLandmarks.NEAR_LIMIT+SwissLandmarks.MID_LIMIT)
	var sites:Array[Dictionary]=[]
	for i in 128:
		var distance:=20.0+2.2*i if i<48 else 160.0+1.7*(i-48)
		var a:=float(i)*2.399963;var p:=focus+Vector3(cos(a),0,sin(a))*distance
		p.y=w.height(p.x,p.z)
		var ht:=12.0+float(i%7)
		var site:Dictionary={"id":"SOURCE-FOREST-FIXTURE-%03d"%i,"p":p,"height":ht,"radius":ht*.019,"yaw":a,"width":.75+float(i%3)*.10,"tile":chosen}
		sites.append(site)
		# Explicit controlled species mix to exercise both batches. Habitat
		# selector itself was checked separately without overwriting sites.
		l.source_tree_species[site.id]=i%2
	var old_sites:=sites.duplicate(true)
	l.tree_sites[chosen]=sites;l._source_build_far(chosen,sites,l.source_far_forest)
	l.sync(focus)
	await physics_frame;await physics_frame
	var nc:int=l.source_near_counts[0]+l.source_near_counts[1];var mc:int=l.source_mid_counts[0]+l.source_mid_counts[1]
	var fc:=0
	for node in l.source_far_forest[chosen]:
		if is_instance_valid(node):fc+=node.multimesh.visible_instance_count
	check(nc==32 and mc==64 and fc==32 and l.near_ids.size()==96 and l.source_far_overflow==0,"actual production mixed-tier instance budget and suppression; no duplicates or overflow")
	check(sites==old_sites and l.tree_sites[chosen].size()==128,"original exact site coordinates, IDs, radii, heights and widths unchanged")
	var root_ok:=true;var rays:=0;var seen:Dictionary={}
	var excluded:Array[RID]=[]
	for tr in l.active_trunks.values():excluded.append(tr.get_rid())
	for id in l.source_near_batch_lookup:
		if not l.active_trunks.has(id):continue
		var slot:Vector2i=l.source_near_batch_lookup[id]
		if seen.has(slot.x):continue
		seen[slot.x]=true
		var body:StaticBody3D=l.active_trunks[id];var record:Transform3D=l.near_transform_records[l.near_lookup[id]]
		var source_site:Dictionary={}
		for site in sites:
			if site.id==id:source_site=site;break
		var c:=body.get_child(0) as CollisionShape3D
		var cylinder:=c.shape as CylinderShape3D
		root_ok=root_ok and record.origin.distance_to(body.position)<.02 and absf(cylinder.radius-float(source_site.radius))<.001 and absf(cylinder.height-float(source_site.height)*.65)<.002
		var query:=PhysicsRayQueryParameters3D.create(body.position+Vector3.UP*2.,body.position-Vector3.UP*2.,1);query.exclude=excluded
		var hit:=root.world_3d.direct_space_state.intersect_ray(query)
		if not hit.is_empty() and hit.collider==floor and absf(hit.position.y-body.position.y)<.03:rays+=1
		if DisplayServer.get_name()!="headless":
			check(record.is_equal_approx(l.source_near_batches[slot.x].multimesh.get_instance_transform(slot.y)),"native instance readback matches actual per-species root submission")
	check(root_ok and seen.size()==2 and rays==2,"both real source species rooted on actual Jolt DTM, unchanged physical cylinders")
	print("SOURCE FOREST QA ",passed,"/",passed+failed," near=",nc," mid=",mc," far=",fc," source_fixture_tile=",chosen)
	quit(0 if failed==0 else 1)
