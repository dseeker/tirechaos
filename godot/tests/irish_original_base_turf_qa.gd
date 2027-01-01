extends SceneTree
## Exact source-pair geometry replacing original generated base LOD0/1.
## Same original roots/ranks/tile ownership plus actual render and solver contact.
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
		if arg.begins_with("--base-turf-dir="):output=arg.trim_prefix("--base-turf-dir=")
		if arg=="--base-turf-headless":headless_source=true
	ck(not output.is_empty() and (DisplayServer.get_name()=="headless" if headless_source else (DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus")),"actual headless source or native Forward+ driver")
	if failures>0:quit(1);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);current_scene=game
	for i in 12:await physics_frame
	world=game.world;var meadow:IrishLivingMeadow=world.regional_upland_landscape.living_meadow;var renderer:IrishOpenGrassAdapter=meadow.grass_renderer
	var expected:=ExperimentalFeatures.runtime_requested(&"irish_opengrass_original_base_turf_review")
	var before:Vector3=game.tire.global_position
	ck(game.state=="READY" and game.stage_score==0 and game.career_hits.hits.is_empty() and is_instance_valid(renderer) and renderer.calibrated_art and renderer.photoleaf_review and renderer.rich_near_canopy and renderer.actual_source_leaf_review and not renderer.short_pasture_species_review and renderer.base_source_turf_review==expected,"actual ordinary calibrated source READY; no mixed dark understorey")
	var grass:Node3D=renderer.grass;var actual:Dictionary=renderer.snapshot()
	var material:ShaderMaterial=grass._material
	var source_profiles:Array=[]
	for mesh:Mesh in grass.base_source_turf_meshes:source_profiles.append(int(mesh.get_faces().size()/3))
	ck(source_profiles==([32,34,32,34,32] if expected else []),"actual original imported source pair face profile")
	ck(grass._base_source_meshes.size()==(2 if expected else 0),"actual only base LOD0/1 replacement resources")
	var stock_counts:Array=[];var stock_profile:Array=[];var source_counts:Array=[]
	for l in grass._meshes.size():
		var stock:MultiMesh=grass._meshes[l]
		stock_counts.append(stock.instance_count);stock_profile.append(int(stock.mesh.get_faces().size()/3))
		if expected and l<2:
			var variant_counts:Array=[]
			for mm:MultiMesh in grass._base_source_meshes[l]:variant_counts.append(mm.instance_count)
			source_counts.append(variant_counts)
			ck(variant_counts==[stock.instance_count,stock.instance_count,stock.instance_count,stock.instance_count,stock.instance_count],"exact original base root prefix count for every source model at LOD"+str(l))
	ck(stock_counts==[3840,2688,1920,1344,768,499,307],"actual unchanged original base rank prefix counts")
	ck(actual.physics_or_score_writes==0 and actual.fixed_density_near==240.0 and actual.fixed_radius_m==28.0 and actual.photo_understorey_submitted_roots==0,"actual density/radius/no mixed understorey unchanged")
	if expected:ck(FileAccess.get_sha256(renderer.BASE_SOURCE_SCENE)=="a615a61ff797a63b0a11a4c46de4e4df175cac15ecdcc5bf9b5a46f4d62b18e0","exact source-pair GLB bytes")
	var root_errors:=0;var actual_native_roots:=0;var actual_tile_errors:=0;var actual_source_tiles:=0;var actual_source_rows:=0;var actual_source_faces:=0;var digests:Array=[]
	if not headless_source:
		ck(material.get_shader_parameter("base_source_turf_review")==expected or (not expected and material.get_shader_parameter("base_source_turf_review")==null),"actual native base source shader flag")
		ck(material.get_shader_parameter("actual_source_leaf_review")==true and material.get_shader_parameter("trail_map")==grass._trails.texture,"actual original atlas and same direct solver trail texture")
		for l in grass._meshes.size():
			var stock:MultiMesh=grass._meshes[l];var rows:=PackedStringArray()
			for i in stock.instance_count:
				var p:=stock.get_instance_transform(i);var rank:=stock.get_instance_custom_data(i)
				rows.append(str(p)+"|"+str(rank.r));actual_native_roots+=1
				if expected and l<2:
					for mm:MultiMesh in grass._base_source_meshes[l]:
						var custom:=mm.get_instance_custom_data(i)
						if mm.buffer.is_empty() or mm.get_instance_transform(i)!=p or not is_equal_approx(custom.r,rank.r) or not is_equal_approx(custom.g,.75) or not is_equal_approx(custom.b,1.0):root_errors+=1
			digests.append(JSON.stringify(Array(rows)).sha256_text())
		for i in grass._tiles.size():
			var tile:MultiMeshInstance3D=grass._tiles[i]
			if not tile.visible or tile.multimesh==null:continue
			var mm:=tile.multimesh;var cell:Vector2i=grass._center+grass._cells[i]
			var gap:float=Vector2(maxi(absi(grass._cells[i].x)-1,0),maxi(absi(grass._cells[i].y)-1,0)).length()*float(grass.tile_size)
			var need:float=grass._keep(gap);var lod:=0
			while lod+1<grass.LOD_FRACTIONS.size() and grass.LOD_FRACTIONS[lod+1]>=need:lod+=1
			if expected and lod<2:
				var variants:Array=grass._base_source_meshes[lod];var variant:=posmod(cell.x*73856093+cell.y*19349663,variants.size())
				if mm!=variants[variant]:actual_tile_errors+=1
				actual_source_tiles+=1;actual_source_rows+=mm.instance_count;actual_source_faces+=mm.instance_count*int(mm.mesh.get_faces().size()/3)
			elif mm!=grass._meshes[lod]:actual_tile_errors+=1
		ck(root_errors==0 and actual_native_roots>10000 and actual_tile_errors==0,"actual native driver exact original root identity/rank, one original tile source, unchanged far LOD2+")
		ck(actual_source_tiles==actual.actual_base_original_source_tiles and actual_source_rows==actual.actual_base_original_source_roots and actual_source_faces==actual.actual_base_original_source_triangles and (actual_source_rows>0 if expected else actual_source_rows==0),"actual submitted source roots and triangles exactly measured")
	else:
		ck(actual_source_tiles==0 and actual_native_roots==0,"headless source only, no native driver readback claim")
	var frames:Array=[]
	if not headless_source:
		frames.append(await _save("00-actual-ready"))
		game.set_process(false);game.set_physics_process(false)
		var cam:=game.camera as Camera3D;cam.set_process(false);cam.set_physics_process(false);cam.make_current()
		for layer in game.find_children("*","CanvasLayer",true,false):layer.visible=false
		var anchors:=[Vector2(-20,-4),Vector2(56,-95),Vector2(313,-115)]
		for i in anchors.size():
			var p:=_actual_turf_site(anchors[i],renderer,meadow)
			ck(p.is_finite(),"actual source grass ground visibility site "+str(i))
			if not p.is_finite():continue
			var row:=await _view(cam,"%02d-actual-source-ground"%(i+1),p,p+Vector2(1.25,.25),.68,.06)
			row.eye_xz=[p.x,p.y];row.eye_height_m=.68;row.ground_comparison=true;frames.append(row)
		frames.append(await _view(cam,"04-actual-moderate-pasture",Vector2(54,-95),Vector2(83,-95),1.35,.2))
		frames.append(await _view(cam,"05-actual-far-pasture",Vector2(220,-160),Vector2(610,-36),28.0,.6))
	var names:=PackedStringArray()
	for child in world.find_children("*","CollisionObject3D",true,false):names.append(str(world.get_path_to(child)))
	names.sort()
	ck(game.tire.global_position==before and game.stage_score==0 and game.career_hits.hits.is_empty() and renderer.find_children("*","CollisionObject3D",true,false).is_empty(),"camera-only source never moves actual physical tire or score/collider")
	var result:Dictionary={"expected":expected,"actual_source":actual,"actual_profiles":source_profiles,"stock_counts":stock_counts,"stock_profiles":stock_profile,"source_counts":source_counts,"native_gpu_buffer_claim":not headless_source,"actual_native_root_errors":root_errors,"actual_native_roots":actual_native_roots,"actual_root_digests":digests,"actual_tile_errors":actual_tile_errors,"actual_source_tiles":actual_source_tiles,"actual_source_rows":actual_source_rows,"actual_source_faces":actual_source_faces,"body_names_sha256":JSON.stringify(Array(names)).sha256_text(),"frames":frames,"checks":checks,"failures":failures}
	print("IRISH_ORIGINAL_BASE_TURF_QA "+JSON.stringify(result))
	game.trace.close();quit(1 if failures>0 else 0)
