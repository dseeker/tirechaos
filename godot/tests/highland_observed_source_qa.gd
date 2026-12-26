extends SceneTree
# Original legal career launch, only prerequisite Irish medal seeded in fixture.
# Real target, physics, contacts and game score; no injected motion/pose/contacts.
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
	print("HIGHLAND FRAME ",JSON.stringify({"label":label,"camera":str(cam.global_transform) if cam else "none","tire":str(g.tire.global_transform),"velocity":str(g.tire.linear_velocity),"score":g.stage_score,"time":g.time}))
func run()->void:
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	g.career.progress.clean_stars[0]=2;g.career.progress.clean_scores[0]=1265
	if not g._career_set_stage(1,CareerProgress.Mode.CAREER):quit(2);return
	for i in 8:await physics_frame
	var w:MountainWorld=g.world
	var art:HighlandSurveyArt=w.highland_survey_art
	var candidate:bool="--highland-observed-habitat" in OS.get_cmdline_user_args()
	check(w.regional_profile is HighlandSurveyTerrain and art!=null and art.observed==candidate,"actual original 1m Highland measured scene and requested art")
	if art==null:quit(3);return
	if candidate:
		check(art.class_at(Vector2(-12,0))==20 and art.class_at(Vector2(-12,-850))==5 and art.class_at(Vector2(-12,-400))==14 and art.class_at(Vector2(-754,-742))==1 and art.class_at(Vector2(20000,0))==-1,"actual source native categorical geographic classification and explicit outside")
		check(art.observed_images.size()==3 and art.images.size()==4 and art.observed_images["exterior_validity"].get_size()==Vector2i(600,600),"actual 30km native coverage validity and original source geometry")
		if "--highland-observed-full-plants" in OS.get_cmdline_user_args():
			check(w.highland_survey_ecology!=null and w.highland_survey_ecology.get("native_full_grass_count")==5,"actual full original five licensed matching near plant meshes loaded")
	elif art!=null:check(not art.observed,"baseline existing authored habitat")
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
	await capture("01-ready",g)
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
	print("HIGHLAND OBSERVED QA ",checks-bad,"/",checks)
	quit(bad)
