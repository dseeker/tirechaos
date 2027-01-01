extends SceneTree
## Actual real native grass source pair vs held mixed crosscard. Same roots,
## physical terrain and tire; camera-only views, no synthetic pixels or contacts.
var checks:=0
var failures:=0
var output:=""
var headless_source:=false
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
		if arg.begins_with("--understorey-pair-dir="):output=arg.trim_prefix("--understorey-pair-dir=")
		if arg=="--understorey-pair-headless":headless_source=true
	ck(not output.is_empty() and (DisplayServer.get_name()=="headless" if headless_source else (DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus")),"actual headless source check or native Forward+ driver witness")
	if failures>0:quit(1);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world;var meadow:IrishLivingMeadow=world.regional_upland_landscape.living_meadow;var renderer:IrishOpenGrassAdapter=meadow.grass_renderer
	var expected:=ExperimentalFeatures.runtime_requested(&"irish_opengrass_source_blade_understory_review")
	var before:Vector3=game.tire.global_position
	ck(game.state=="READY" and game.stage_score==0 and game.career_hits.hits.is_empty() and is_instance_valid(renderer) and renderer.calibrated_art and renderer.photoleaf_review and renderer.rich_near_canopy and renderer.actual_source_leaf_review and renderer.short_pasture_species_review and renderer.understorey_pair_review==expected,"actual ordinary calibrated source photoleaf READY and independent near canopy state")
	var grass:Node3D=renderer.grass
	var actual:Dictionary=renderer.snapshot()
	var material:ShaderMaterial=grass._material
	var source_under_profiles:Array=[]
	for mesh:Mesh in grass.photo_understorey_meshes:source_under_profiles.append(mesh.get_faces().size()/3)
	ck(source_under_profiles==([32,34,32,34,32] if expected else [18,18,18,18,18]),"actual effective imported pair/source-photo geometry profiles")
	ck(actual.photo_understorey_source==(renderer.UNDERSTOREY_PAIR_SCENE if expected else renderer.SHORT_SCENE) and actual.photo_understorey_density_near==256.0 and actual.photo_understorey_fade_end_m==5.0,"actual source identity and fixed same root density/fade")
	if expected:
		ck(FileAccess.get_sha256(renderer.UNDERSTOREY_PAIR_SCENE)=="a615a61ff797a63b0a11a4c46de4e4df175cac15ecdcc5bf9b5a46f4d62b18e0","exact intact source-pair geometry bytes")
	var source_root_counts:Array=[]
	for group:Array in grass._under_meshes:
		var count:=0
		for mm:MultiMesh in group:count+=mm.instance_count
		source_root_counts.append(count)
	ck(source_root_counts.size()==4 and int(source_root_counts[0])==4096,"actual source count separate from native GPU buffer")
	if headless_source:
		ck(actual.physics_or_score_writes==0 and game.tire.global_position==before and game.stage_score==0 and game.career_hits.hits.is_empty(),"source preflight no gameplay mutation")
		print("IRISH_UNDERSTOREY_PAIR_SOURCE_QA "+JSON.stringify({"expected":expected,"actual_source":actual,"actual_profiles":source_under_profiles,"source_root_counts":source_root_counts,"native_gpu_buffer_claim":false,"checks":checks,"failures":failures}))
		game.trace.close();quit(1 if failures>0 else 0);return
	var active:Variant=material.get_shader_parameter("short_pasture_species_review")
	ck(active==true,"actual held mixed source shader unchanged for all arms")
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
	var source_profiles:=[10,12,10,22,44,40,37,53];var main_points:Dictionary={}
	for k in 4:
		var rows:Dictionary={};var mesh_group:Array=[]
		mesh_group=grass._actual_extra_meshes[k]
		for variant in mesh_group.size():
			var mm:MultiMesh=mesh_group[variant];var profile:=mm.mesh.get_faces().size()/3
			if true:
				ck(profile==source_profiles[variant],"actual intact original source leaf triangle count "+str(variant))
				var arrays:=mm.mesh.surface_get_arrays(0);var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV];var uv2:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2];var tangent:PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT]
				ck(vertices.size()==uv.size() and vertices.size()==uv2.size() and tangent.size()==vertices.size()*4,"actual imported original atlas UV and tangent arrays")
				if k==0:actual_variants.append({"faces":profile,"roots":mm.instance_count,"source":mm.mesh.resource_path})
			for local in mm.instance_count:
				var pose:=mm.get_instance_transform(local);var custom:=mm.get_instance_custom_data(local);var i:=roundi(custom.r*6400.0-.5)
				var p:=Vector2(pose.origin.x,pose.origin.z);var key:=Vector2i(floori(p.x*20.0),floori(p.y*20.0));var exact:=Vector2i(roundi(p.x*100000.0),roundi(p.y*100000.0))
				if rows.has(i) or absf(custom.g-(.65 if variant>=4 else .75))>.00001 or i%source_profiles.size()!=variant:extra_root_errors+=1
				rows[i]=str(pose)+"|"+str(custom.r)
				if k==0:
					extra_roots+=1
					if p.x<0.0 or p.x>=4.0 or p.y<0.0 or p.y>=4.0 or extra_grid_cells.has(key) or original_points.has(exact):extra_root_errors+=1
					extra_grid_cells[key]=true;main_points[exact]=true
		var ordered:=PackedStringArray()
		for i in rows.size():
			if not rows.has(i):extra_root_errors+=1;continue
			ordered.append(rows[i])
		actual_extra_rank_digests.append(JSON.stringify(Array(ordered)).sha256_text())
	ck(extra_roots==6400 and extra_grid_cells.size()==6400 and extra_root_errors==0,"actual exact same unique 5cm roots and ranks")
	ck(actual.extra_submitted_blades>0 and actual.extra_source_density_near==400.0 and actual.extra_source_fade_end_m==8.5,"actual independent same rich near canopy source coverage")
	ck(grass._actual_extra_meshes.size()==4 and grass._extra_meshes.is_empty() and actual.actual_leaf_source_meshes==8,"actual prior source leaf active, source-specific narrow shapes only positive")
	var under_root_errors:=0;var under_roots:=0;var under_cells:Dictionary={};var under_profiles:Array=[];var under_digest:Array=[]
	if true:
		ck(FileAccess.get_sha256(renderer.SHORT_SCENE)=="9a36f2ff8a1f67e3940f0bce6fe97a2bae7721b0e3c04f3163ea75fb5e4060ed","exact actual original narrow/source-photo tuft asset")
		var color2:=material.get_shader_parameter("short_species_color") as Texture2D;var normal2:=material.get_shader_parameter("short_species_normal") as Texture2D;var orm2:=material.get_shader_parameter("short_species_orm") as Texture2D
		ck(is_instance_valid(color2) and is_instance_valid(normal2) and is_instance_valid(orm2) and color2.resource_path==renderer.SHORT_COLOR and normal2.resource_path==renderer.SHORT_NORMAL and orm2.resource_path==renderer.SHORT_ORM,"actual second original photographed source PBR bound")
		for k in grass._under_meshes.size():
			var ordered:Dictionary={}
			for variant in grass._under_meshes[k].size():
				var mm:MultiMesh=grass._under_meshes[k][variant];var profile:=mm.mesh.get_faces().size()/3
				if k==0:under_profiles.append(profile)
				for local in mm.instance_count:
					var pose:=mm.get_instance_transform(local);var custom:=mm.get_instance_custom_data(local);var i:=roundi(custom.r*4096.0-.5);var p:=Vector2(pose.origin.x,pose.origin.z);var key:=Vector2i(floori(p.x*16.0),floori(p.y*16.0));var exact:=Vector2i(roundi(p.x*100000.0),roundi(p.y*100000.0))
					if ordered.has(i) or i%5!=variant or absf(custom.g-.55)>.00001:under_root_errors+=1
					ordered[i]=str(pose)+"|"+str(custom.r)
					if k==0:
						under_roots+=1
						if under_cells.has(key) or original_points.has(exact) or main_points.has(exact) or p.x<0.0 or p.x>=4.0 or p.y<0.0 or p.y>=4.0:under_root_errors+=1
						under_cells[key]=true
			var list:=PackedStringArray()
			for i in ordered.size():
				if not ordered.has(i):under_root_errors+=1;continue
				list.append(ordered[i])
			under_digest.append(JSON.stringify(Array(list)).sha256_text())
		ck(under_roots==4096 and under_cells.size()==4096 and under_root_errors==0 and under_profiles==([32,34,32,34,32] if expected else [18,18,18,18,18]),"actual separate 4096 unique 6.25cm source-photo understorey roots, no original duplicate, actual selected five source pair or old crossed profiles")
		var bad_tiles:=0
		for i in grass._under_tiles.size():
			var key:Vector2i=grass._under_cells[i];var gap:=Vector2(maxi(absi(key.x)-1,0),maxi(absi(key.y)-1,0)).length()*float(grass.tile_size)
			if grass._under_tiles[i].visible and gap>5.0:bad_tiles+=1
		ck(bad_tiles==0 and actual.photo_understorey_density_near==256.0 and actual.photo_understorey_fade_end_m==5.0 and actual.photo_understorey_submitted_roots>0,"actual bounded separate understorey native submission")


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
	var moderate:Dictionary=await _view(cam,"04-actual-moderate-pasture",Vector2(55,-95),Vector2(61,-94),1.25,.04);moderate["ground_comparison"]=true;frames.append(moderate)
	var frame:Dictionary=await _view(cam,"05-actual-field-editorial",Vector2(22,-12),Vector2(68,-10),2.4,.60);frame["ground_comparison"]=false;frames.append(frame)
	ck(game.tire.global_position==before and game.stage_score==0 and game.career_hits.hits.is_empty(),"actual camera-only inspections never alter tire, score or ledger")
	print("IRISH_UNDERSTOREY_PAIR_NATIVE_QA "+JSON.stringify({"expected":expected,"actual":actual,"actual_base_root_digest":base_root_digest,"actual_base_counts":base_counts,"actual_base_profiles":base_profiles,"actual_extra_source_roots":extra_roots,"actual_extra_driver_errors":extra_root_errors,"actual_extra_rank_digests":actual_extra_rank_digests,"actual_source_leaf_variants":actual_variants,"actual_under_roots":under_roots,"actual_under_errors":under_root_errors,"actual_under_profiles":under_profiles,"actual_under_rank_digests":under_digest,"source":exact_source,"body_names_sha256":JSON.stringify(Array(bodies)).sha256_text(),"frames":frames,"checks":checks,"failures":failures}))
	game.trace.close();quit(1 if failures>0 else 0)
