extends SceneTree
## Bounded actual Swiss source-tile review, not a full scene or player run.
## Separate native invocations differ only in catalog flag. Never move a
## registered body for its picture. Physics remains frozen in READY seat.
const Catalog=preload("res://scripts/swiss/swiss_full_resort_catalog.gd")
const Stage=preload("res://scripts/swiss/swiss_nextgen_stage.gd")
const CASES={"5719":{"recipe":"ski_goggles_case","distance":2.8,"height":1.25,"look_height":.48},"7615":{"recipe":"ski_rack","distance":4.3,"height":1.8,"look_height":.87},"6074":{"recipe":"snow_cannon_shell","distance":4.3,"height":1.8,"look_height":.75}}
var out:="";var case_id:=""
func _initialize()->void:call_deferred("run")
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func body_snapshot(body:RigidBody3D)->Dictionary:
	var rows:Array=[]
	for c in body.get_children():
		if c is CollisionShape3D:
			var shape:Shape3D=c.shape
			var points:Variant=shape.points if shape is ConvexPolygonShape3D else (vec(shape.size) if shape is BoxShape3D else str(shape))
			rows.append([str(c.transform),shape.get_class(),str(points),shape.margin])
	return {"id":body.get_meta("target_id"),"transform":str(body.global_transform),"linear":vec(body.linear_velocity),"angular":vec(body.angular_velocity),"frozen":body.freeze,"sleeping":body.sleeping,"mass":body.mass,"com":vec(body.center_of_mass),"layers":[body.collision_layer,body.collision_mask],"ccd":body.continuous_cd,"geometry_signature":JSON.stringify(rows).sha256_text()}
func configure_compact_visual(world:SwissTerrain,key:Vector2i)->void:
	# Exact stock material configuration from SwissTerrain.build; deliberately
	# only 3x3 actual source tiles, center collision uses actual _activate.
	world.crag_lod_enabled=WorldPreviewProfile.enabled("--swiss-survey-crags")
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/swiss_geospatial.gdshader")
	preload("res://scripts/swiss/swiss_surface_detail.gd").select_shader(mat,WorldPreviewProfile.enabled("--swiss-surface-detail"),false)
	mat.set_shader_parameter("leafy_meadow",preload("res://assets/terrain/leafy_grass_albedo.jpg"))
	mat.set_shader_parameter("swiss_village_realist",WorldPreviewProfile.enabled("--swiss-village-realist"))
	mat.set_shader_parameter("swiss_visual_grade","--baseline-swiss-visual" not in OS.get_cmdline_user_args())
	preload("res://scripts/swiss/swiss_photo_macro.gd").configure(mat,WorldPreviewProfile.enabled("--swiss-photo-macro"),false)
	for role in ["snow","rock","grass"]:
		var id:String={"snow":"snow_02","rock":"marble_cliff_03","grass":"short_grass"}[role]
		for channel in ["albedo","normal","roughness"]:mat.set_shader_parameter(role+"_"+channel,load("res://assets/terrain/%s_%s.jpg"%[id,channel]))
	preload("res://scripts/swiss/swiss_surface_detail.gd").configure(mat,WorldPreviewProfile.enabled("--swiss-surface-detail"),false)
	world.visual_material=mat
	for z in [-1,0,1]:
		for x in [-1,0,1]:
			var k:=key+Vector2i(x,z)
			if k.x<0 or k.y<0 or k.x>=SwissTerrain.CHUNKS or k.y>=SwissTerrain.CHUNKS:continue
			var m:=MeshInstance3D.new();m.mesh=world._coarse_mesh(k);m.material_override=mat;m.position=world._chunk_origin(k);m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;world.add_child(m);world.coarse[k]=m
	world._activate(key)
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--review-site="):case_id=a.trim_prefix("--review-site=")
	if out.is_empty() or not CASES.has(case_id) or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)):
		printerr("Native physical Forward+ and an explicit site 5719/7615/6074 plus capture dir required. No substitute.");quit(2);return
	if WorldPreviewProfile.enabled("--swiss-survey-detail") or ExperimentalFeatures.runtime_requested(&"terrain3d_swiss"):
		printerr("This fixture uses exact prior compact 10m source; disable survey-detail/Terrain3D separately.");quit(3);return
	DirAccess.make_dir_recursive_absolute(out);RenderingServer.render_loop_enabled=false;root.size=Vector2i(1280,720)
	var world:=SwissTerrain.new();root.add_child(world)
	for i in SwissTerrain.POND_LOCS.size():
		var q:Vector2=SwissTerrain.POND_LOCS[i]
		world.ponds.append({"center":q,"radius":22. if i==3 else 24.,"depth":.38,"level":SwissTerrain.DEM.height(q.x,q.y)-.30})
	var landmarks:=SwissLandmarks.new();root.add_child(landmarks);landmarks.configure(world,false)
	var registry:=SwissTargetField.new();root.add_child(registry);registry.configure(world,true,landmarks)
	var spec:Dictionary={};var expected_id:="SWISS-TARGET-"+case_id
	for list in registry.placements.values():
		for s in list:
			if s.id==expected_id:spec=s;break
	if spec.is_empty() or registry.source_count!=8976 or (Catalog.allowed() and str(spec.get("full_resort_recipe",""))!=CASES[case_id].recipe):printerr("Actual registered source site mismatch");quit(4);return
	var p:Vector2=spec.position;var h:=world.height(p.x,p.y);var key:=world._chunk_key(Vector3(p.x,h,p.y))
	configure_compact_visual(world,key)
	if not world.fine.has(key):quit(5);return
	var field:=SwissTargetField.new();root.add_child(field);field.world=world;field.visual=true;field.resort_landmarks=landmarks;field.placements[key]=[spec];field.sync(Vector3(p.x,h,p.y))
	var body:RigidBody3D=field.live.get(expected_id)
	if not is_instance_valid(body) or not body.freeze or bool(body.get_meta("full_resort_gear",false))!=Catalog.allowed():printerr("Wrong actual source body");quit(6);return
	# Exact production lighting setup without instantiating the whole stage.
	var light_source=Stage.new();light_source._lighting();var optics:CameraAttributesPhysical=light_source.exposure.duplicate()
	for c in light_source.get_children():
		if c is WorldEnvironment or c is DirectionalLight3D:light_source.remove_child(c);root.add_child(c)
	light_source.free()
	var cam:=Camera3D.new();root.add_child(cam);cam.make_current();optics.frustum_near=.12;optics.frustum_far=1800.;optics.frustum_focal_length=12./tan(deg_to_rad(52.*.5));optics.frustum_focus_distance=CinematicLens.hyperfocal_m(optics.frustum_focal_length,optics.exposure_aperture);cam.attributes=optics
	var config:Dictionary=CASES[case_id]
	# Same physical eye/look direction for BOTH arms, never object-relative.
	var center:=Vector3(p.x,h+float(config.look_height),p.y)
	var side:=Vector2(-.82,.57).normalized()*float(config.distance)
	var eye:=Vector3(p.x+side.x,world.height(p.x+side.x,p.y+side.y)+float(config.height),p.y+side.y)
	cam.position=eye;cam.look_at(center)
	var before:=body_snapshot(body)
	paused=true;RenderingServer.render_loop_enabled=true
	for i in 48:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image();var name:=case_id+("-active" if Catalog.allowed() else "-stock")+"-ready.png"
	var err:=ERR_CANT_CREATE if im==null or im.is_empty() else im.save_png(out.path_join(name))
	RenderingServer.render_loop_enabled=false
	var after:=body_snapshot(body)
	var input_hashes:Dictionary={}
	for path in ["scripts/regional_target_catalog.gd","scripts/swiss/swiss_full_resort_catalog.gd","scripts/swiss/swiss_target_field.gd","scripts/swiss/swiss_nextgen_stage.gd","scripts/swiss/swiss_terrain.gd","assets/elevation/swiss/swiss_dem_10m.res","shaders/swiss_geospatial.gdshader","assets/skies/kloofendal_43d_clear_puresky.hdr"]:input_hashes[path]=FileAccess.get_sha256("res://"+path)
	var row={"fixture":"actual compact registered source site; ready, no physics launch; local source terrain only, no full scenery claim","active":Catalog.allowed(),"source_id":expected_id,"source_position_xz":[p.x,p.y],"source_category":spec.category,"source_mass":spec.mass,"recipe":config.recipe,"source_hashes":input_hashes,"eye":vec(eye),"look":vec(center),"fov":optics.get_fov(),"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"before":before,"after":after,"physical_pose_unchanged":before==after,"image_sha256":FileAccess.get_sha256(out.path_join(name)) if err==OK else "","width":im.get_width() if err==OK else 0,"height":im.get_height() if err==OK else 0}
	var f:=FileAccess.open(out.path_join(name+".json"),FileAccess.WRITE)
	if f!=null:f.store_string(JSON.stringify(row,"\t")+"\n");f.close()
	print("SWISS CATALOG ACTUAL LOCAL MATCHED READY ",JSON.stringify(row));quit(0 if err==OK and before==after and row.width==1280 and row.height==720 and f!=null else 7)
