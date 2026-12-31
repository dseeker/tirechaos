extends SceneTree
## Actual real native grass source material inspection. Same geometry source,
## physical terrain and tire; camera-only views, no synthetic pixels or contacts.
var checks:=0
var failures:=0
var output:=""
var game:Node3D
var world:MountainWorld
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func _save(name:String)->Dictionary:
	RenderingServer.render_loop_enabled=true
	for i in 2:await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();var filename:=output+"/"+name+".png"
	var ok:=image!=null and not image.is_empty() and image.save_png(filename)==OK
	ck(ok,"actual native "+name)
	RenderingServer.render_loop_enabled=false
	return {"name":name,"hash":FileAccess.get_sha256(filename) if ok else "","resolution":[image.get_width(),image.get_height()] if ok else []}
func _view(cam:Camera3D,name:String,p:Vector2,q:Vector2,height:float,target_height:float)->Dictionary:
	cam.global_position=Vector3(p.x,world.surface_fx_height(p.x,p.y)+height,p.y)
	cam.look_at(Vector3(q.x,world.surface_fx_height(q.x,q.y)+target_height,q.y));cam.fov=52.0
	world.sync_region(Vector3(p.x,world.surface_fx_height(p.x,p.y),p.y))
	var landscape:=world.regional_upland_landscape
	landscape.sync(cam.global_position,Vector3.ZERO,true)
	if is_instance_valid(landscape.ground_ecology):landscape.ground_ecology.sync(cam.global_position,true)
	if is_instance_valid(landscape.living_meadow):landscape.living_meadow._sync(p,true)
	for i in 3:await process_frame
	return await _save(name)
func _actual_turf_site(anchor:Vector2,renderer:IrishOpenGrassAdapter,meadow:IrishLivingMeadow)->Vector2:
	# Deterministic current actual grass and mask source, not a chosen image.
	# A ground-only close framing excludes time-varying distant birds/props.
	for radius:float in [0.0,1.0,2.0,3.0,4.0,6.0,8.0,10.0]:
		for i in 12:
			var p:=anchor+Vector2.from_angle(float(i)*TAU/12.0)*radius
			var q:=p+Vector2(1.25,.25)
			if renderer.covers(p) and renderer.covers(q) and meadow._safe(p) and meadow._safe(q):return p
	return Vector2.INF
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--actual-leaf-dir="):output=arg.trim_prefix("--actual-leaf-dir=")
	ck(DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus","actual native Forward+ display")
	if failures>0:quit(1);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world;var meadow:IrishLivingMeadow=world.regional_upland_landscape.living_meadow;var renderer:IrishOpenGrassAdapter=meadow.grass_renderer
	var expected:=ExperimentalFeatures.runtime_requested(&"irish_opengrass_actual_leaf_geometry_review")
	var before:Vector3=game.tire.global_position
	ck(game.state=="READY" and game.stage_score==0 and game.career_hits.hits.is_empty() and is_instance_valid(renderer) and renderer.calibrated_art and renderer.photoleaf_review and renderer.rich_near_canopy and renderer.actual_source_leaf_review==expected,"actual ordinary calibrated source photoleaf READY and independent near canopy state")
	var grass:Node3D=renderer.grass
	var actual:Dictionary=renderer.snapshot()
	var material:ShaderMaterial=grass._material
	var active:Variant=material.get_shader_parameter("actual_source_leaf_review")
	ck((active==true) if expected else (active==false or active==null),"actual native shader rich near canopy flag")
	var exact_source:="res://assets/irish_surface/grass_medium_01_color.png"
	if renderer.photoleaf_review:
		var leaf:=material.get_shader_parameter("photoleaf_atlas") as Texture2D
		ck(is_instance_valid(leaf) and leaf.get_width()==1024 and leaf.get_height()==1024 and leaf.resource_path==exact_source,"actual native imported real source leaf texture bound")
		ck(FileAccess.get_sha256(exact_source)=="0b15017104fee94babe56cc29e7f6d3f19f41aa7517303fb12fb8a2fe870d8d5","exact existing source atlas original bytes")
	# Actual driver MultiMesh root transform/rank proof. Dummy headless
	# renderer returns identity and must not validate this geometry.
	var base_root_digest:Array=[];var base_profiles:Array=[];var base_counts:Array=[];var extra_root_errors:=0;var extra_grid_cells:Dictionary={};var extra_roots:=0
	var probe:=MultiMesh.new();probe.transform_format=MultiMesh.TRANSFORM_3D;probe.mesh=BoxMesh.new();probe.instance_count=1;probe.set_instance_transform(0,Transform3D(Basis.IDENTITY,Vector3(2.5,7.25,-3.0)))
	ck(probe.get_instance_transform(0).origin==Vector3(2.5,7.25,-3.0) and not probe.buffer.is_empty(),"actual nonidentity renderer driver buffer")
	var original_points:Dictionary={}
	for k in grass._meshes.size():
		var mm:MultiMesh=grass._meshes[k];var rows:=PackedStringArray()
		for i in mm.instance_count:
			var pose:=mm.get_instance_transform(i);var custom:=mm.get_instance_custom_data(i)
			rows.append(str(pose)+"|"+str(custom))
			if k==0:original_points[Vector2i(roundi(pose.origin.x*100000.0),roundi(pose.origin.z*100000.0))]=true
		base_root_digest.append(JSON.stringify(Array(rows)).sha256_text());base_counts.append(mm.instance_count);base_profiles.append(mm.mesh.get_faces().size()/3)
	var actual_extra_rank_digests:Array=[];var actual_variants:Array=[]
	var source_profiles:=[14,10,10,22]
	for k in 4:
		var rows:Dictionary={};var mesh_group:Array=[]
		if expected:mesh_group=grass._actual_extra_meshes[k]
		else:mesh_group=[grass._extra_meshes[k]]
		for variant in mesh_group.size():
			var mm:MultiMesh=mesh_group[variant];var profile:=mm.mesh.get_faces().size()/3
			if expected:
				ck(profile==source_profiles[variant],"actual intact original source leaf triangle count "+str(variant))
				var arrays:=mm.mesh.surface_get_arrays(0);var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV];var uv2:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2];var tangent:PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT]
				ck(vertices.size()==uv.size() and vertices.size()==uv2.size() and tangent.size()==vertices.size()*4,"actual imported original atlas UV and tangent arrays")
				if k==0:actual_variants.append({"faces":profile,"roots":mm.instance_count,"source":mm.mesh.resource_path})
			for local in mm.instance_count:
				var pose:=mm.get_instance_transform(local);var custom:=mm.get_instance_custom_data(local);var i:=roundi(custom.r*6400.0-.5)
				var p:=Vector2(pose.origin.x,pose.origin.z);var key:=Vector2i(floori(p.x*20.0),floori(p.y*20.0));var exact:=Vector2i(roundi(p.x*100000.0),roundi(p.y*100000.0))
				if rows.has(i) or absf(custom.g-(.75 if expected else 1.0))>.00001 or (expected and i%4!=variant):extra_root_errors+=1
				rows[i]=str(pose)+"|"+str(custom.r)
				if k==0:
					extra_roots+=1
					if p.x<0.0 or p.x>=4.0 or p.y<0.0 or p.y>=4.0 or extra_grid_cells.has(key) or original_points.has(exact):extra_root_errors+=1
					extra_grid_cells[key]=true
		var ordered:=PackedStringArray()
		for i in rows.size():
			if not rows.has(i):extra_root_errors+=1;continue
			ordered.append(rows[i])
		actual_extra_rank_digests.append(JSON.stringify(Array(ordered)).sha256_text())
	ck(extra_roots==6400 and extra_grid_cells.size()==6400 and extra_root_errors==0,"actual exact same unique 5cm roots and ranks")
	ck(actual.extra_submitted_blades>0 and actual.extra_source_density_near==400.0 and actual.extra_source_fade_end_m==8.5,"actual independent same rich near canopy source coverage")
	if expected:
		ck(grass._actual_extra_meshes.size()==4 and grass._extra_meshes.is_empty() and actual.actual_leaf_source_meshes==4,"actual original four source meshes, no duplicate supplemental ribbons")
		ck(FileAccess.get_sha256(renderer.LEAF_SCENE)=="d92c91940148b6f6a2d126b6c29eaa840a016d38598ebd33e5934046f53624fe","exact actual original source geometry GLB")
		var normal:=material.get_shader_parameter("actual_leaf_normal") as Texture2D;var orm:=material.get_shader_parameter("actual_leaf_orm") as Texture2D
		ck(is_instance_valid(normal) and is_instance_valid(orm) and normal.resource_path==renderer.LEAF_NORMAL and orm.resource_path==renderer.LEAF_ORM,"actual source normal and ORM bound with original source color")
	else:ck(grass._actual_extra_meshes.is_empty() and grass._extra_meshes.size()==4 and actual.actual_leaf_source_meshes==0,"saved OFF retains actual prior rich ribbons")

	ck(actual.base_submitted_blades>200000 and actual.base_submitted_triangles>1000000 and actual.actual_height_sample_error_m<.002 and actual.physics_or_score_writes==0,"actual same fixed source grass geometry and physical seat")
	var bodies:=PackedStringArray()
	for child in world.find_children("*","CollisionObject3D",true,false):bodies.append(str(world.get_path_to(child)))
	bodies.sort()
	var frames:Array=[];frames.append(await _save("00-actual-ready"))
	game.set_process(false);game.set_physics_process(false);var cam:=game.camera as Camera3D;cam.set_process(false);cam.set_physics_process(false);cam.make_current()
	for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
	var anchors:Array[Vector2]=[Vector2(-18.0,-5.0),Vector2(55.0,-95.0),Vector2(310.0,-115.0)]
	for i in anchors.size():
		var p:=_actual_turf_site(anchors[i],renderer,meadow)
		ck(p.is_finite(),"actual current safe dry source turf site "+str(i))
		if not p.is_finite():continue
		var frame:Dictionary=await _view(cam,"0"+str(i+1)+"-actual-source-ground",p,p+Vector2(1.25,.25),.68,.04)
		frame["eye_xz"]=[p.x,p.y];frame["eye_height_m"]=.68;frame["ground_comparison"]=true;frames.append(frame)
	# Wider editorial shot remains a real game camera-only inspection, but
	# no raw pixel parity claim for time-varying scenic actor/sky pixels.
	var frame:Dictionary=await _view(cam,"04-actual-field-editorial",Vector2(22,-12),Vector2(68,-10),2.4,.60);frame["ground_comparison"]=false;frames.append(frame)
	ck(game.tire.global_position==before and game.stage_score==0 and game.career_hits.hits.is_empty(),"actual camera-only inspections never alter tire, score or ledger")
	print("IRISH_ACTUAL_LEAF_NATIVE_QA "+JSON.stringify({"expected":expected,"actual":actual,"actual_base_root_digest":base_root_digest,"actual_base_counts":base_counts,"actual_base_profiles":base_profiles,"actual_extra_source_roots":extra_roots,"actual_extra_driver_errors":extra_root_errors,"actual_extra_rank_digests":actual_extra_rank_digests,"actual_source_leaf_variants":actual_variants,"source":exact_source,"body_names_sha256":JSON.stringify(Array(bodies)).sha256_text(),"frames":frames,"checks":checks,"failures":failures}))
	game.trace.close();quit(1 if failures>0 else 0)
