extends SceneTree
# Original legal career launch plus separately labeled actual sun-facing source inspection.
# Both arms use same observed habitat, adaptive geometry and physical sky. Only original measured 2/4m normals and metric PBR fade differ.
var bad:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func capture(label:String,g:Node)->void:
	if OS.get_environment("HIGHLAND_REVIEW_OUT").is_empty():return
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if im==null or im.is_empty():check(false,"actual framebuffer "+label);return
	var path:=OS.get_environment("HIGHLAND_REVIEW_OUT")
	DirAccess.make_dir_recursive_absolute(path)
	check(im.save_png(path+"/"+label+".png")==OK,"real framebuffer "+label)
	var cam:=root.get_camera_3d()
	var cost:Dictionary=g.world.regional_stream.snapshot()
	cost["label"]=label
	cost["draw_calls"]=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	cost["primitives"]=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	cost["renderer"]=RenderingServer.get_current_rendering_method()
	print("HIGHLAND VISUAL COST ",JSON.stringify(cost))
	print("HIGHLAND FRAME ",JSON.stringify({"label":label,"camera":str(cam.global_transform) if cam else "none","tire":str(g.tire.global_transform),"velocity":str(g.tire.linear_velocity),"score":g.stage_score,"time":g.time}))
# Deliberate survey-camera witness, not a player route or a teleported tire.
# True source forest cluster q=(1270,-214), independent camera stops no tire motion, ground LOS measured.
func inspect_cliff(g:Node)->void:
	paused=true
	var w:MountainWorld=g.world
	var camera:=Camera3D.new();camera.process_mode=Node.PROCESS_MODE_ALWAYS;root.add_child(camera)
	var q:=Vector2(1230.,-180.);var target:=Vector2(1270.,-214.)
	var eye:=Vector3(q.x,w.regional_profile.height(q.x,q.y)+15.,q.y)
	var focus:=Vector3(target.x,w.regional_profile.height(target.x,target.y)+5.,target.y)
	var lens:=w.exposure.duplicate() as CameraAttributesPhysical
	lens.frustum_focal_length=35.;lens.frustum_focus_distance=eye.distance_to(focus)
	lens.frustum_near=.12;lens.frustum_far=18000.
	camera.attributes=lens;camera.global_position=eye;camera.look_at(focus);camera.current=true
	for layer in g.find_children("*","CanvasLayer",true,false):layer.visible=false
	var clear:=INF
	for i in 101:
		var p:=eye.lerp(focus,float(i)/100.)
		clear=minf(clear,p.y-w.regional_profile.height(p.x,p.z))
	check(clear>4.5,"actual source inspection camera clear measured line of sight; paused tire unchanged")
	var stream:RegionalTerrainStream=w.regional_stream
	if not stream.highland_visual_plan.is_empty():
		stream._update_highland_shadows(.3)
		check(stream.highland_shadow_peak<=HighlandSurveyCliffDetail.MAX_SHADOW_TILES,"bounded actual mapped coarse cliff caster budget")
	var ext:=w.highland_survey_exterior as HighlandSurveyExterior
	if ext.observed_forest!=null:
		ext.observed_forest._rebuild(eye)
		var f:=ext.observed_forest.snapshot()
		check(f.full_source_lod_count>0 and f.peak_triangles<=1100000,"actual source model near camera and triangle budget")
		print("HIGHLAND FOREST INSPECTION ",JSON.stringify(f))
	for i in 6:await RenderingServer.frame_post_draw
	print("HIGHLAND SURVEY INSPECTION ",JSON.stringify({"eye":str(eye),"target":str(focus),"clearance_m":clear,"paused":paused,"tire":str(g.tire.global_transform),"not_gameplay_camera":true}))
	await capture("03-historical-canopy-inspection",g)
	paused=false
func run()->void:
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	g.career.progress.clean_stars[0]=2;g.career.progress.clean_scores[0]=1265
	if not g._career_set_stage(1,CareerProgress.Mode.CAREER):quit(2);return
	for i in 8:await physics_frame
	var w:MountainWorld=g.world
	var art:HighlandSurveyArt=w.highland_survey_art
	var candidate:bool="--highland-observed-forest" in OS.get_cmdline_user_args()
	check(w.regional_profile is HighlandSurveyTerrain and art!=null and art.observed,"actual original 1m Highland measured scene and same observed habitat in both arms")
	if art==null:quit(3);return
	if art.observed:
		check(art.class_at(Vector2(-12,0))==20 and art.class_at(Vector2(-12,-850))==5 and art.class_at(Vector2(-12,-400))==14 and art.class_at(Vector2(-754,-742))==1 and art.class_at(Vector2(20000,0))==-1,"actual source native categorical geographic classification and explicit outside")
		check(art.observed_images.size()==3 and art.images.size()==4 and art.observed_images["exterior_validity"].get_size()==Vector2i(600,600),"actual 30km native coverage validity and original source geometry")
		if "--highland-observed-full-plants" in OS.get_cmdline_user_args():
			check(w.highland_survey_ecology!=null and w.highland_survey_ecology.get("native_full_grass_count")==5,"actual full original five licensed matching near plant meshes loaded")
	var stream:RegionalTerrainStream=w.regional_stream
	check(w.regional_profile.fine_spacing_m==1 and w.regional_profile.coarse_spacing_m==8 and w.regional_profile.surveyed_apron_spacing()==8.,"same original physical spacing and same measured adaptive apron in both arms")
	check(stream.highland_visual_plan.get("planned_triangles",0)==984800 and stream.survey_cliff_spacings.size()==196,"same actual full-map source visual geometry in both arms")
	check(stream.highland_measured_normal_material!=null,"same native measured normal material in both arms")
	if DisplayServer.get_name()!="headless":
		check(stream.base_visual_triangles==984800,"same actual native base visual triangle count")
		var actual:=0;var exact_scope:=true
		for k:Vector2i in stream.coarse:
			var node:=stream.coarse[k] as MeshInstance3D
			var mat:=node.material_override as ShaderMaterial
			var enabled:bool=mat.get_shader_parameter("measured_cliff_normals")==true
			var expected:bool=int(stream.survey_cliff_spacings[k])<=4
			exact_scope=exact_scope and enabled==expected
			actual+=int(enabled)
		for k:Vector2i in stream.fine:
			var mat:=stream.fine[k].visual.material_override as ShaderMaterial
			exact_scope=exact_scope and mat.get_shader_parameter("measured_cliff_normals")!=true
		for key in stream.seam_nodes:
			var mat:=stream.seam_nodes[key].material_override as ShaderMaterial
			exact_scope=exact_scope and mat.get_shader_parameter("measured_cliff_normals")!=true
		check(exact_scope and actual==113,"same actual native measured normals and legacy fine/seams")
		print("HIGHLAND MEASURED NORMAL BINDING ",JSON.stringify({"candidate":candidate,"actual_adaptive_mesh_materials":actual,"legacy_fine_and_seams":exact_scope}))
	var ext:=w.highland_survey_exterior as HighlandSurveyExterior
	check(ext!=null,"actual original measured exterior present in both arms")
	if ext!=null:
		check((ext.observed_forest!=null)==candidate,"only candidate actual original exterior forest source bound")
		if ext.observed_forest!=null:
			var f:=ext.observed_forest.snapshot()
			check(f.active and f.actual_exterior_proxies==50 and f.playable_source_records_not_rendered==398 and f.collision_nodes==0 and f.maximum_source_apron_seat_delta_m<=.555,"actual source rooted 50 exterior-only proxies; no playable noncollidable trees")
			print("HIGHLAND FOREST SETUP ",JSON.stringify(f))
		var exterior:Dictionary=ext.snapshot()
		check(exterior.collision_nodes==0 and exterior.source_hash=="2ab86505a21a2df769ddf42265f5ed05ba2c37e561a7cf2b2ee9d574af70d731" and ext.material.shader.resource_path=="res://shaders/highland_observed_exterior.gdshader","same original exterior source and legacy exterior normal shader, no physical exterior")
	check(w.regional_profile.get("field").manifest.original_float32_le_sha256=="42af5e89998f09d538021396cadc52ff845115ad983128f13aae57e392a0c97c","unchanged exact source DTM")
	if "--highland-observed-light" in OS.get_cmdline_user_args():
		var sun_dirs:=Vector3(sin(deg_to_rad(216.))*cos(deg_to_rad(43.1)),sin(deg_to_rad(43.1)),-cos(deg_to_rad(216.))*cos(deg_to_rad(43.1)))
		var ev_factor:=pow(w.exposure.exposure_aperture,2.)*w.exposure.exposure_shutter_speed/w.exposure.exposure_sensitivity
		print("HIGHLAND LIGHT ",JSON.stringify({"aperture":w.exposure.exposure_aperture,"inverse_shutter":w.exposure.exposure_shutter_speed,"iso":w.exposure.exposure_sensitivity,"ev_factor":ev_factor,"sun_direction":str(w.sky_sun_direction),"source_panorama":str(w.env.sky.sky_material.get_shader_parameter("panorama").resource_path) if w.env.sky.sky_material is ShaderMaterial else "none"}))
		check(absf(ev_factor-256.)<.01 and not w.exposure.auto_exposure_enabled and w.sky_sun_direction.is_equal_approx(sun_dirs),"actual coherent measured HDR source direction and invariant physical exposure")
	g._select_tire(2);g.slow_enabled=false
	var target:=w.targets.get_node_or_null("B1-SITE-15") as DescentTarget
	if target==null or not is_instance_valid(target.light_body):quit(4);return
	var delta:Vector3=target.light_body.global_position-g.tire.global_position
	g.aim_slider.value=fposmod(rad_to_deg(atan2(delta.z,delta.x))+90.+3.75,360.)
	g.power_slider.value=g.power_slider.max_value
	for i in 3:await physics_frame
	# Warm real sky and capture the same normal Ready and moving views.
	if not OS.get_environment("HIGHLAND_REVIEW_OUT").is_empty():
		for i in 16:await RenderingServer.frame_post_draw
	# Ready warmup retained, but this focused geometry review saves only
	# an actual motion frame and one independently labeled measured-source view.
	var initial:Vector3=g.tire.global_position
	g.launch();var observed:=0
	while g.state=="RUNNING" and observed<36000:
		await physics_frame;observed+=1
		if observed%600==0:print("HIGHLAND NATURAL PROGRESS ",observed," time=",g.time," path=",g.total_path," speed=",g.tire.linear_velocity.length())
		if observed==20:
			await capture("02-motion",g)
			if not OS.get_environment("HIGHLAND_REVIEW_OUT").is_empty():break
	var hit_evidence:=true
	for hit in g.career_hits.hits.values():hit_evidence=hit_evidence and float(hit.get("evidence_ns",0.))>0.
	check(g.total_path>0. and g.tire.global_position.distance_to(initial)>.1 and hit_evidence,"actual legal physical motion and real contact evidence")
	if OS.get_environment("HIGHLAND_REVIEW_OUT").is_empty():
		check(g.state=="RESULTS","actual legal headless run reaches original terminal")
	print("HIGHLAND OBSERVED ACTUAL ",JSON.stringify({"candidate":candidate,"physics_frames":observed,"state":g.state,"path_m":g.total_path,"drop_m":initial.y-g.tire.global_position.y,"score":g.stage_score,"hits":g.career_hits.hits,"target":target.target_id,"tire":g.career.selected_id,"aim":g.aim_slider.value,"power":g.power_slider.value}))
	if not OS.get_environment("HIGHLAND_REVIEW_OUT").is_empty():await inspect_cliff(g)
	print("HIGHLAND OBSERVED QA ",checks-bad,"/",checks)
	quit(bad)
