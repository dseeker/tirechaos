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
		if rd==null or driver!="vulkan" or not ("llvmpipe" in device.to_lower() or "lavapipe" in device.to_lower()) or warmup!=4 or first_warmup!=14 or expected_size!=Vector2i(720,405) or source_sha.length()!=40 or not source_sha.is_valid_hex_number(false):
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
	if scenic_actual!=scenic_requested or not game.world.survey_detail.full_coverage_enabled:
		printerr("Expected exact full national source and requested actual scenic ring");quit(4);return
	if not en.has_meta(DesktopVisualQuality.SURVEYED_META):printerr("Both variants require actual surveyed cinema lighting");quit(4);return
	var actual_surface:=material.shader.resource_path==Detail.SHADER and bool(material.get_shader_parameter("swiss_surface_detail_enabled"))
	var rock_requested:="--swiss-genuine-rock" in OS.get_cmdline_user_args()
	var rock_actual:=bool(material.get_shader_parameter("swiss_genuine_rock_enabled"))
	var rock_color:Texture2D=material.get_shader_parameter("swiss_layered_rock_color_height")
	var rock_surface:Texture2D=material.get_shader_parameter("swiss_layered_rock_surface")
	if rock_actual!=rock_requested or rock_color==null or rock_surface==null:printerr("Actual rock material variant mismatch");quit(4);return
	if software and (not actual_surface or not root.use_taa or root.msaa_3d!=Viewport.MSAA_2X or not bool(material.get_shader_parameter("swiss_photo_macro_enabled"))):
		printerr("Software review quality or photo macro guard failed");quit(4);return
	if actual!=requested:
		print("Actual physical exposure did not match requested variant");quit(4);return
	var southwest:=select_rock(Vector2(-2960,3680))
	var summit:=select_rock(Vector2(SwissTerrain.TRUE_SUMMIT_M))
	var north:=select_rock(Vector2(-761.6,-3369.4))
	var west:=select_rock(Vector2(-4499.2,3752.0))
	if not southwest.is_finite() or not summit.is_finite() or not north.is_finite() or not west.is_finite():printerr("Missing actual surveyed rock face at one site");quit(5);return
	await rock_shot("01-southwest-close-rock",southwest,9.0,56.)
	await rock_shot("02-summit-close-rock",summit,11.0,58.)
	await rock_shot("03-north-close-rock",north,9.0,57.)
	await rock_shot("04-west-close-rock",west,10.0,58.)
	await rock_shot("05-southwest-medium-rock",southwest,45.0,63.)
	var file:=FileAccess.open(out.path_join("swiss-rock-views.json"),FileAccess.WRITE)
	if file==null:quit(5);return
	file.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"driver":driver,"device":device,"software_review":software,"source_sha":source_sha,"warmup_frames":warmup,"first_warmup_frames":first_warmup,"lighting":lighting_report(),"surface_detail":actual_surface,"taa":root.use_taa,"msaa":root.msaa_3d,"physical_units":true,"capture_kind":"actual SwissTerrain inspection; no launch/score mutation","shader":material.shader.resource_path,"candidate":actual,"scenic_requested":scenic_requested,"scenic_actual":scenic_actual,"scenic_snapshot":scenic.snapshot() if scenic_actual else {},"full_survey":game.world.survey_detail.full_coverage_enabled,"rock_requested":rock_requested,"rock_actual":rock_actual,"rock_color_path":rock_color.resource_path,"rock_surface_path":rock_surface.resource_path,"photo_macro":material.get_shader_parameter("swiss_photo_macro_enabled"),"args":OS.get_cmdline_user_args(),"shots":rows},"\t")+"\n")
	file.close()
	quit(1 if failures>0 or rows.size()!=5 else 0)

# Choose an actual localized exposed physical rock face from measured slope,
# not placed geometry or a synthetic material sphere. Every arm makes the
# same deterministic source-only selection and records the physical surface.
func select_rock(center:Vector2)->Vector2:
	game.world.request_chunks(Vector3(center.x,game.world.height(center.x,center.y),center.y))
	var best:=Vector2.INF
	for radius in [150,350,650]:
		best=rock_search(center,radius)
		if best.is_finite():break
	if not best.is_finite():return best
	# Activate the selected area's existing physical national source first,
	# then select within its active source region. No rendered mesh edits.
	game.world.request_chunks(Vector3(best.x,game.world.height(best.x,best.y),best.y))
	return rock_search(best,80)
func rock_search(center:Vector2,radius:int)->Vector2:
	var best:=Vector2.INF;var score:=-INF
	for dz in range(-radius,radius+1,10):
		for dx in range(-radius,radius+1,10):
			var p:=center+Vector2(dx,dz)
			if p.x< -4940 or p.x>5260 or p.y< -5260 or p.y>4940:continue
			var n:Vector3=game.world.normal_at(p.x,p.y)
			if n.y>.72 or game.world.surface_kind(p.x,p.y)!="ROCK":continue
			var rank:=1.0-absf(n.y-.42)*1.1-p.distance_to(center)*.001
			if rank>score:best=p;score=rank
	return best
func rock_shot(label:String,p:Vector2,distance:float,vfov:float)->void:
	game.world.request_chunks(Vector3(p.x,game.world.height(p.x,p.y),p.y))
	var h:float=game.world.height(p.x,p.y);var normal:Vector3=game.world.normal_at(p.x,p.y)
	var tangent:=Vector3.UP.cross(normal).normalized()
	if tangent.length_squared()<.001:tangent=Vector3.RIGHT
	var target:=Vector3(p.x,h+.22,p.y)
	var offset:=normal*distance+tangent*distance*.16+Vector3.UP*distance*.15
	await shot(label,p,offset,target,vfov)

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
	var row:={"name":label,"frames":frames,"draws":draws,"primitives":primitives,"source_xz_m":[q.x,q.y],"terrain_altitude_m":game.world.altitude_m(ground.y),"ground_world":LabTrace.vec(ground),"eye_world":LabTrace.vec(eye),"target_world":LabTrace.vec(target),"physical_surface_kind":game.world.surface_kind(q.x,q.y),"physical_normal_y":game.world.normal_at(q.x,q.y).y,"camera_distance_to_target_m":eye.distance_to(target),"physical_vertical_fov_deg":physical.get_fov(),"physical_focal_mm":physical.frustum_focal_length,"manual_ev100":log(physical.exposure_aperture*physical.exposure_aperture*physical.exposure_shutter_speed*100.0/physical.exposure_sensitivity)/log(2.0),"width":im.get_width(),"height":im.get_height(),"sha256":FileAccess.get_sha256(out.path_join(label+".png"))}
	rows.append(row);print("ACTUAL SWISS SURFACE VIEW ",JSON.stringify(row))

func lighting_report()->Dictionary:
	var env:=en.environment
	return {"camera_shutter":(en.camera_attributes as CameraAttributesPhysical).exposure_shutter_speed,"sun_lux":sun.light_intensity_lux,"sun_direction":LabTrace.vec(sun.global_basis.z.normalized()),"sun_temperature":sun.light_temperature,"shadow_distance":sun.directional_shadow_max_distance,"sky_nits":env.background_intensity,"sky_radiance_size":env.sky.radiance_size,"sky_process_mode":env.sky.process_mode,"sky_shader":env.sky.sky_material.shader.resource_path if env.sky.sky_material is ShaderMaterial else "panorama","ambient_energy":env.ambient_light_energy,"tonemap":env.tonemap_mode,"tonemap_exposure":env.tonemap_exposure,"ssao":env.ssao_enabled,"ssao_radius":env.ssao_radius,"ssil":env.ssil_enabled,"ssil_radius":env.ssil_radius,"volumetric_fog":env.volumetric_fog_enabled,"volumetric_density":env.volumetric_fog_density,"fog_density":env.fog_density,"fog_aerial_perspective":env.fog_aerial_perspective}
