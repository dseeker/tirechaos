extends SceneTree
# Native Forward+ actual surveyed terrain, exact matched source positions
# and physical camera calibration. Three matched invocations isolate physical exposure and exterior source geometry.
# Full 2m national source enabled in every review arm. Not a synthetic swatch or a rolling run.
const Detail=preload("res://scripts/swiss/swiss_surface_detail.gd")
var game:Node3D
var out:=""
var rows:Array[Dictionary]=[]
var failures:=0
var warmup:=48
var first_warmup:=48
var en:WorldEnvironment
var sun:DirectionalLight3D
var software:=false
var source_sha:=""
var expected_size:=Vector2i.ZERO
func _initialize()->void:call_deferred("run")
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for child in node.get_children():hide_canvas(child)
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a=="--software-forward-plus-review":software=true
		if a.begins_with("--capture-warmup-frames="):warmup=int(a.trim_prefix("--capture-warmup-frames="))
		if a.begins_with("--capture-first-warmup-frames="):first_warmup=int(a.trim_prefix("--capture-first-warmup-frames="))
		if a.begins_with("--capture-source-sha="):source_sha=a.trim_prefix("--capture-source-sha=")
		if a.begins_with("--capture-expected-size="):
			var pieces:=a.trim_prefix("--capture-expected-size=").split("x")
			if pieces.size()==2:expected_size=Vector2i(int(pieces[0]),int(pieces[1]))
	if out.is_empty() or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)):
		print("Requires native physical Forward+; no Compatibility/headless substitution.");quit(2);return
	var rd:RenderingDevice=RenderingServer.get_rendering_device()
	var driver:=RenderingServer.get_current_rendering_driver_name()
	var device:=rd.get_device_name() if rd else "none"
	if software:
		if rd==null or driver!="vulkan" or not ("llvmpipe" in device.to_lower() or "lavapipe" in device.to_lower()) or warmup!=4 or first_warmup!=14 or expected_size!=Vector2i(480,270) or source_sha.length()!=40 or not source_sha.is_valid_hex_number(false):
			printerr("Software Forward+ explicit renderer/size/warmup/SHA guard failed: ",device," ",driver);quit(2);return
	elif warmup!=48 or first_warmup!=48:
		printerr("Native review requires 48 warmup frames");quit(2);return
	print("SWISS FORWARD REVIEW DEVICE ",JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"driver":driver,"device":device,"display":DisplayServer.get_name(),"software_review":software,"source_sha":source_sha}))
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("contact_shadows",false,false);settings.set_value("outdoor_atmosphere",0,false)
	var runtime:=CareerRuntime.new();runtime.read_only=true
	for i in 4:
		runtime.progress.clean_stars[i]=2
		runtime.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	runtime.progress.selected_tire="suv";runtime.selected_id="suv"
	set_meta("swiss_stage_runtime",runtime)
	game=load("res://scenes/swiss_nextgen_stage.tscn").instantiate();root.add_child(game)
	game.select_release(3)
	for i in 4:await physics_frame
	if not is_instance_valid(game.tire) or not is_instance_valid(game.director):quit(3);return
	game.set_process(false);game.set_physics_process(false)
	game.director.set_process(false);game.director.set_physics_process(false)
	hide_canvas(root)
	for child in game.get_children():
		if child is WorldEnvironment:en=child
		if child is DirectionalLight3D:sun=child
	if en==null or sun==null or not en.camera_attributes is CameraAttributesPhysical:quit(3);return
	var requested:="--swiss-daylight-exposure" in OS.get_cmdline_user_args()
	var material:ShaderMaterial=game.world.visual_material
	var actual:=bool(en.get_meta("swiss_daylight_exposure_candidate",false))
	var scenic_requested:="--swiss-scenic-40m" in OS.get_cmdline_user_args()
	var scenic:Node3D=game.world.scenic_ring.refined_ring
	var scenic_actual:=is_instance_valid(scenic) and bool(scenic.data_ready)
	var national_visual:Node3D=game.world.national_visual_lod
	var national_requested:="--swiss-national-visual-lod" in OS.get_cmdline_user_args()
	if national_requested!=is_instance_valid(national_visual):printerr("Actual national visual LOD opt-in mismatch");quit(4);return
	if is_instance_valid(national_visual):national_visual.set_process(false)
	if scenic_actual!=scenic_requested or not game.world.survey_detail.full_coverage_enabled:
		printerr("Expected exact full national source and requested actual scenic ring");quit(4);return
	if not en.has_meta(DesktopVisualQuality.SURVEYED_META):printerr("Both variants require actual surveyed cinema lighting");quit(4);return
	var actual_surface:=material.shader.resource_path==Detail.SHADER and bool(material.get_shader_parameter("swiss_surface_detail_enabled"))
	if software and (not actual_surface or not root.use_taa or root.msaa_3d!=Viewport.MSAA_2X or not bool(material.get_shader_parameter("swiss_photo_macro_enabled"))):
		printerr("Software review quality or photo macro guard failed");quit(4);return
	if actual!=requested:
		print("Actual physical exposure did not match requested variant");quit(4);return
	var summit:=Vector2(SwissTerrain.TRUE_SUMMIT_M)
	var east:Vector2=game.world.local_from_lv95(SwissTerrain.VALLEYS[4].lv95)
	var church:=Vector3(east.x,game.world.height(east.x,east.y)+22,east.y)
	await shot("01-summit-east-valley",summit,Vector3(0,22,0),church,62.0)
	var middle:=Vector2(-2960,3680)
	var rock:=Vector3(middle.x,game.world.height(middle.x,middle.y)+7,middle.y)
	await shot("02-southwest-rock-snowline",middle,Vector3(-60,45,75),rock,58.0)
	await shot("03-bergwinkel-valley",east,Vector3(-70,40,80),church-Vector3.UP*13,57.0)
	var north:Vector2=game.world.local_from_lv95(SwissTerrain.VALLEYS[1].lv95)
	var forest:=Vector3(north.x,game.world.height(north.x,north.y)+12,north.y)
	await shot("04-north-forest-valley",north,Vector3(60,45,-80),forest,58.0)
	var near:=Vector2(-400,460)
	var target:=Vector3(near.x+20,game.world.height(near.x+20,near.y)+1.2,near.y)
	await shot("05-near-ground-contact",near,Vector3(-6,4,0),target,65.0)
	await shot("06-diagnostic-north-flank",Vector2(-761.595825195312,-3369.4423828125),Vector3(-3.928466796876,26.0,41.352783203125),Vector3(-742.523315429688,774.2373046875,-3409.31567382812),65.0)
	await shot("07-diagnostic-southwest-flank",Vector2(-4499.19482421875,3751.9580078125),Vector3(9.482421875,31.71337890625,40.442138671875),Vector3(-4493.853515625,984.687805175781,3708.08203125),65.0)
	var file:=FileAccess.open(out.path_join("swiss-scenic-views.json"),FileAccess.WRITE)
	if file==null:quit(5);return
	file.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"driver":driver,"device":device,"software_review":software,"source_sha":source_sha,"warmup_frames":warmup,"first_warmup_frames":first_warmup,"lighting":lighting_report(),"surface_detail":actual_surface,"taa":root.use_taa,"msaa":root.msaa_3d,"physical_units":true,"capture_kind":"actual SwissTerrain inspection; no launch/score mutation","shader":material.shader.resource_path,"candidate":actual,"scenic_requested":scenic_requested,"scenic_actual":scenic_actual,"scenic_snapshot":scenic.snapshot() if scenic_actual else {},"full_survey":game.world.survey_detail.full_coverage_enabled,"national_visual_requested":national_requested,"national_visual_actual":is_instance_valid(national_visual),"photo_macro":material.get_shader_parameter("swiss_photo_macro_enabled"),"args":OS.get_cmdline_user_args(),"shots":rows},"\t")+"\n")
	file.close()
	quit(1 if failures>0 or rows.size()!=7 else 0)

func shot(label:String,q:Vector2,offset:Vector3,target:Vector3,vfov:float)->void:
	var ground:=Vector3(q.x,game.world.height(q.x,q.y),q.y)
	game.world.request_chunks(ground);game.landmarks.sync(ground)
	var eye:=ground+offset
	eye.y=maxf(eye.y,game.world.height(eye.x,eye.z)+maxf(2.0,offset.y*.22))
	var cam:EverestScaleDirector=game.director
	cam.make_current();cam.global_position=eye;cam.look_at(target)
	var physical:CameraAttributesPhysical=game.exposure.duplicate()
	physical.frustum_near=.12;physical.frustum_far=12000.0
	physical.frustum_focal_length=12.0/tan(deg_to_rad(vfov*.5))
	physical.frustum_focus_distance=CinematicLens.hyperfocal_m(physical.frustum_focal_length,physical.exposure_aperture)
	cam.attributes=physical
	var visual_lod:Node3D=game.world.national_visual_lod
	if is_instance_valid(visual_lod):visual_lod.sync_view(cam,true)
	RenderingServer.render_loop_enabled=true
	var draws:=0
	var primitives:=0
	var frames:=first_warmup if rows.is_empty() else warmup
	for i in frames:
		await process_frame
		await RenderingServer.frame_post_draw
		draws=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		print("SWISS FORWARD REVIEW FRAME ",label," ",i+1," draws=",draws," primitives=",primitives)
	var im:=root.get_texture().get_image()
	var err:=ERR_CANT_CREATE if im==null or im.is_empty() else im.save_png(out.path_join(label+".png"))
	RenderingServer.render_loop_enabled=false
	if err!=OK or draws<=0 or primitives<=0 or (expected_size!=Vector2i.ZERO and im.get_size()!=expected_size):
		failures+=1;printerr("SWISS SURFACE CAPTURE ERROR ",label," ",err);return
	var row:={"name":label,"frames":frames,"draws":draws,"primitives":primitives,"source_xz_m":[q.x,q.y],"terrain_altitude_m":game.world.altitude_m(ground.y),"ground_world":LabTrace.vec(ground),"eye_world":LabTrace.vec(eye),"target_world":LabTrace.vec(target),"physical_vertical_fov_deg":physical.get_fov(),"physical_focal_mm":physical.frustum_focal_length,"national_visual_lod":visual_lod.snapshot() if is_instance_valid(visual_lod) else {},"manual_ev100":log(physical.exposure_aperture*physical.exposure_aperture*physical.exposure_shutter_speed*100.0/physical.exposure_sensitivity)/log(2.0),"width":im.get_width(),"height":im.get_height(),"sha256":FileAccess.get_sha256(out.path_join(label+".png"))}
	rows.append(row);print("ACTUAL SWISS SURFACE VIEW ",JSON.stringify(row))

func lighting_report()->Dictionary:
	var env:=en.environment
	return {"camera_shutter":(en.camera_attributes as CameraAttributesPhysical).exposure_shutter_speed,"sun_lux":sun.light_intensity_lux,"sun_direction":LabTrace.vec(sun.global_basis.z.normalized()),"sun_temperature":sun.light_temperature,"shadow_distance":sun.directional_shadow_max_distance,"sky_nits":env.background_intensity,"sky_radiance_size":env.sky.radiance_size,"sky_process_mode":env.sky.process_mode,"sky_shader":env.sky.sky_material.shader.resource_path if env.sky.sky_material is ShaderMaterial else "panorama","ambient_energy":env.ambient_light_energy,"tonemap":env.tonemap_mode,"tonemap_exposure":env.tonemap_exposure,"ssao":env.ssao_enabled,"ssao_radius":env.ssao_radius,"ssil":env.ssil_enabled,"ssil_radius":env.ssil_radius,"volumetric_fog":env.volumetric_fog_enabled,"volumetric_density":env.volumetric_fog_density,"fog_density":env.fog_density,"fog_aerial_perspective":env.fog_aerial_perspective}
