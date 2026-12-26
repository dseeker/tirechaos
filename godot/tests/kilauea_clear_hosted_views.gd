extends SceneTree
# Actual surveyed career environment. Both variants differ only in authored
# lava refinement material/plume. Inspection cameras, not playtest or actual eruption.
var game:Node3D
var world:MountainWorld
var survey:KilaueaSurveyRegion
var material:ShaderMaterial
var cam:Camera3D
var exposure:CameraAttributesPhysical
var out:=""
var source_sha:=""
var rows:Array[Dictionary]=[]
var failures:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-source-sha="):source_sha=a.trim_prefix("--capture-source-sha=")
	var rd:RenderingDevice=RenderingServer.get_rendering_device()
	var driver:=RenderingServer.get_current_rendering_driver_name()
	var device:=rd.get_device_name() if rd else "none"
	if out.is_empty() or source_sha.length()!=40 or not source_sha.is_valid_hex_number(false) or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or driver!="vulkan" or rd==null or not ("llvmpipe" in device.to_lower() or "lavapipe" in device.to_lower()) or not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)):
		printerr("Actual CPU Vulkan Forward+ renderer/physical profile required");quit(2);return
	print("KILAUEA FORWARD REVIEW DEVICE ",JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"driver":driver,"device":device,"source_sha":source_sha}))
	if DirAccess.make_dir_recursive_absolute(out)!=OK:quit(2);return
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("contact_shadows",false,false);settings.set_value("outdoor_atmosphere",0,false)
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game);await ticks(4)
	game.career.read_only=true
	for i in 6:game.career.progress.clean_stars[i]=2 if i<3 else 0
	if not game._career_set_stage(3,CareerProgress.Mode.CAREER):quit(3);return
	await ticks(6)
	world=game.world;survey=world.regional_profile as KilaueaSurveyRegion
	if survey==null or not survey.loaded or survey.basin_heat==null or not is_instance_valid(world.caldera_atmosphere) or not world.caldera_atmosphere.desktop:quit(3);return
	material=world.ground_material
	var candidate:=WorldPreviewProfile.enabled("--kilauea-clear-day")
	var actual:=world.caldera_atmosphere.clear_day()
	if not bool(material.get_shader_parameter("kilauea_lava_surface")) or not bool(material.get_shader_parameter("kilauea_lava_refined")) or not world.caldera_atmosphere.refined_plume() or not world.caldera_atmosphere.cooled_margin() or not bool(material.get_shader_parameter("kilauea_cooled_margin")):quit(4);return
	if candidate!=actual or not bool(material.get_shader_parameter("kilauea_survey")) or not bool(material.get_shader_parameter("kilauea_basalt")) or not bool(material.get_shader_parameter("kilauea_basin_heat")) or root.msaa_3d!=Viewport.MSAA_2X or not root.use_taa:
		printerr("Actual material or quality profile mismatch");quit(4);return
	exposure=world.exposure
	cam=game.camera;cam.make_current()
	game.set_process(false);game.set_physics_process(false)
	cam.set_process(false);cam.set_physics_process(false)
	world.caldera_atmosphere.set_process(false)
	for c in game.find_children("*","CanvasLayer",true,false):c.visible=false
	var tire_pose:Transform3D=game.tire.global_transform
	# Both near/mid/wide shots are physically registered to the same actual
	# terrain posts and authored SDF. No fake water plane or camera image.
	await shot("01-wide-basin",Vector2(920,460),Vector3(-235,210,-195),57.,8.0)
	await shot("02-mid-basin",Vector2(800,300),Vector3(-45,32,-35),62.,8.0)
	await shot("03-near-crust",Vector2(920,460),Vector3(-8,7,-6),62.,8.0)
	await shot("04-near-crust-later",Vector2(920,460),Vector3(-8,7,-6),62.,18.0)
	await shot("05-crust-boundary",Vector2(750,260),Vector3(-8,12,-16),65.,8.0)
	await shot("06-authored-small-pool",Vector2(350,100),Vector3(-11,18,-16),62.,8.0)
	await shot("07-rim-horizon",Vector2(920,460),Vector3(-880,500,-460),67.,8.0,170.)
	await shot("08-rim-sky",Vector2(920,460),Vector3(-880,500,-460),67.,8.0,400.)
	var same_ready:bool=game.tire.global_transform==tire_pose and game.state=="READY"
	var f:=FileAccess.open(out.path_join("kilauea-clear-views.json"),FileAccess.WRITE)
	if f==null:quit(5);return
	var sun:=world.caldera_atmosphere.sunlight
	f.store_string(JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"driver":driver,"adapter":RenderingServer.get_video_adapter_name(),"device":device,"software_review":true,"physical_units":true,"source_sha":source_sha,"taa":root.use_taa,"msaa":root.msaa_3d,"candidate":actual,"plume_luminance":world.caldera_atmosphere.plume_material.get_shader_parameter("scene_luminance"),"shader":material.shader.resource_path,"survey":survey.survey_snapshot(),"same_ready_tire":same_ready,"authored_heat_not_observed_lava":true,"lighting":{"sky_source":(world.env.sky.sky_material as ShaderMaterial).get_shader_parameter("panorama").resource_path,"sun_temperature":sun.light_temperature,"sun_angular_distance":sun.light_angular_distance,"sun_lux":sun.light_intensity_lux,"sun_direction":LabTrace.vec(sun.global_basis.z),"sky_nits":world.env.background_intensity,"tonemap":world.env.tonemap_mode,"ambient_energy":world.env.ambient_light_energy,"fog_density":world.env.fog_density},"args":OS.get_cmdline_user_args(),"shots":rows},"\t")+"\n")
	f.close();quit(1 if failures>0 or rows.size()!=8 or not same_ready else 0)
func shot(label:String,q:Vector2,offset:Vector3,vfov:float,phase:float,target_lift:=0.0)->void:
	var focus:=Vector3(q.x,world.surface_fx_height(q.x,q.y)+.4,q.y)
	world.sync_region(focus,Vector3.ZERO);await ticks(2)
	var eye:=focus+offset
	eye.y=maxf(eye.y,world.surface_fx_height(eye.x,eye.z)+maxf(2.0,offset.y*.22))
	var target:=focus+Vector3.UP*target_lift
	cam.global_position=eye;cam.look_at(target)
	world.caldera_atmosphere._apply_haze(world.caldera_atmosphere.altitude_for_world_y(eye.y),true)
	var physical:CameraAttributesPhysical=exposure.duplicate()
	physical.frustum_near=.12;physical.frustum_far=10000.0
	physical.frustum_focal_length=12.0/tan(deg_to_rad(vfov*.5))
	physical.frustum_focus_distance=CinematicLens.hyperfocal_m(physical.frustum_focal_length,physical.exposure_aperture)
	cam.attributes=physical
	material.set_shader_parameter("wind_clock",phase)
	world.caldera_atmosphere._upload_plumes(20 if world.caldera_atmosphere.detailed else 15,phase)
	RenderingServer.render_loop_enabled=true
	var frames:=14 if rows.is_empty() else 4
	var draws:=0;var primitives:=0
	for i in frames:
		await process_frame
		await RenderingServer.frame_post_draw
		draws=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		print("KILAUEA FORWARD REVIEW FRAME ",label," ",i+1," draws=",draws," primitives=",primitives)
	var im:=root.get_texture().get_image()
	var err:=ERR_CANT_CREATE if im==null or im.is_empty() else im.save_png(out.path_join(label+".png"))
	RenderingServer.render_loop_enabled=false
	if err!=OK or draws<=0 or primitives<=0 or im.get_size()!=Vector2i(480,270):
		failures+=1;printerr("KILAUEA CAPTURE ERROR ",label," ",err);return
	var row:={"name":label,"source_xz_m":[q.x,q.y],"terrain_altitude_m":survey.absolute_elevation(q.x,q.y),"lava_sdf_m":survey.lava_signed_distance(q.x,q.y),"ground_world":LabTrace.vec(focus),"eye_world":LabTrace.vec(eye),"target_world":LabTrace.vec(target),"fog_density":world.env.fog_density,"fog_altitude_m":world.caldera_atmosphere.latest.altitude_proxy_m,"physical_vertical_fov_deg":physical.get_fov(),"physical_focal_mm":physical.frustum_focal_length,"manual_ev100":log(physical.exposure_aperture*physical.exposure_aperture*physical.exposure_shutter_speed*100.0/physical.exposure_sensitivity)/log(2.0),"phase_s":phase,"frames":frames,"draws":draws,"primitives":primitives,"width":im.get_width(),"height":im.get_height(),"sha256":FileAccess.get_sha256(out.path_join(label+".png"))}
	rows.append(row);print("ACTUAL KILAUEA LAVA VIEW ",JSON.stringify(row))
