extends SceneTree
# Native Forward+ same-source A/B, not a gameplay score test. Separate
# invocations differ only by --surveyed-cinema-lighting. No real profile write.
# Physical camera's own lens parameters are set explicitly, rather than
# merely assigning Camera3D.fov (which physical attributes override).
var game:Node3D
var cam:EverestScaleDirector
var en:WorldEnvironment
var sun:DirectionalLight3D
var stage:=4
var out:=""
var rows:Array[Dictionary]=[]
var capture_errors:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func hide_canvas(node:Node)->void:
	if node is CanvasLayer:node.visible=false
	for c in node.get_children():hide_canvas(c)
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-stage="):stage=int(a.trim_prefix("--capture-stage="))
	if out.is_empty() or stage not in [4,5] or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)):
		print("Requires native Forward+ photometric rendering; no Compatibility/headless substitution.");quit(2);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("contact_shadows",false,false);settings.set_value("outdoor_atmosphere",0,false)
	var runtime:=CareerRuntime.new();runtime.read_only=true
	for i in stage:
		runtime.progress.clean_stars[i]=2;runtime.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	runtime.progress.selected_tire="suv";runtime.selected_id="suv"
	set_meta("swiss_stage_runtime" if stage==4 else "everest_stage_runtime",runtime)
	game=load("res://scenes/swiss_nextgen_stage.tscn" if stage==4 else "res://scenes/everest_nextgen_stage.tscn").instantiate()
	root.add_child(game)
	await ticks(6)
	if not is_instance_valid(game.tire) or not is_instance_valid(game.director):quit(3);return
	for c in game.get_children():
		if c is WorldEnvironment:en=c
		if c is DirectionalLight3D:sun=c
	if en==null or sun==null or not en.camera_attributes is CameraAttributesPhysical:quit(3);return
	cam=game.director;cam.make_current()
	game.set_process(false);game.set_physics_process(false)
	cam.set_process(false);cam.set_physics_process(false)
	hide_canvas(root)
	if stage==4:
		var summit:=Vector2(SwissTerrain.TRUE_SUMMIT_M)
		var east:Vector2=game.world.local_from_lv95(SwissTerrain.VALLEYS[4].lv95)
		var church:=Vector3(east.x,game.world.height(east.x,east.y)+22,east.y)
		await snap_site("01-summit-valley",summit,Vector3(0,22,0),church,62.0)
		var middle:=Vector2(-2960,3680)
		var rock:=Vector3(middle.x,game.world.height(middle.x,middle.y)+7,middle.y)
		await snap_site("02-southwest-rock-snowline",middle,Vector3(-60,45,75),rock,58.0)
		await snap_site("03-bergwinkel-valley",east,Vector3(-70,40,80),church-Vector3.UP*13.0,57.0)
	else:
		var summit:Vector3=game.tire.global_position
		var look:=summit+Vector3(62.0*4.8,0,0)
		look.y=game.world.height(look.x,look.z)+62.0*.13
		await snap_site("01-summit",Vector2(summit.x,summit.z),Vector3(-62.0*.55,62.0*.50,62.0*.25),look,62.0)
		for site in [["02-east-ridge",Vector2(1454.052,-4.847),80.0],["03-southwest-glacier",Vector2(-2237.987,1138.951),55.0]]:
			var q:Vector2=site[1];var span:float=site[2];var p:=Vector3(q.x,game.world.height(q.x,q.y),q.y)
			var n:Vector3=game.world.normal_at(p.x,p.z);var downhill:=Vector3(n.x,0,n.z).normalized()
			if downhill.length_squared()<.3:downhill=Vector3.RIGHT
			var side:=Vector3(-downhill.z,0,downhill.x)
			var target:=p+downhill*span*.72;target.y=game.world.height(target.x,target.z)+span*.05
			await snap_site(site[0],q,-downhill*span*.60+side*span*.28+Vector3.UP*span*.42,target,62.0)
	var report:={"stage":stage,"renderer":RenderingServer.get_current_rendering_method(),"physical_units":true,"candidate":DesktopVisualQuality.surveyed_enabled(),"capture_kind":"actual native inspection at matched camera coordinates, not a rolling run","shots":rows}
	var file:=FileAccess.open(out.path_join("surveyed-daylight-views.json"),FileAccess.WRITE)
	if file==null:quit(4);return
	file.store_string(JSON.stringify(report,"\t")+"\n")
	file.close()
	quit(1 if capture_errors>0 or rows.size()!=3 else 0)

func snap_site(label:String,q:Vector2,offset:Vector3,target:Vector3,vfov:float)->void:
	var p:=Vector3(q.x,game.world.height(q.x,q.y),q.y)
	game.world.request_chunks(p)
	if stage==4:
		game.landmarks.sync(p)
		game.landmarks.finish_grass_for_audit()
		if is_instance_valid(game.terrain3d_visual):
			game.terrain3d_visual.sync(p);game.terrain3d_visual.set_camera(cam)
	var eye:=p+offset
	eye.y=maxf(eye.y,game.world.height(eye.x,eye.z)+12.0)
	cam.global_position=eye;cam.look_at(target)
	var physical:CameraAttributesPhysical=en.camera_attributes.duplicate()
	physical.frustum_near=.2;physical.frustum_far=12000.0
	physical.frustum_focal_length=12.0/tan(deg_to_rad(vfov*.5))
	physical.frustum_focus_distance=CinematicLens.hyperfocal_m(physical.frustum_focal_length,physical.exposure_aperture)
	cam.attributes=physical
	# Explicit warm-up on each pose for incremental HDR radiance + temporal
	# AA, rather than measuring the unsettled first frame after a cut.
	RenderingServer.render_loop_enabled=true
	for i in 48:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var err:=ERR_CANT_CREATE if im==null or im.is_empty() else im.save_png(out.path_join(label+".png"))
	if err!=OK:
		capture_errors+=1
		print("FAILED CAPTURE ",label," error=",err)
		RenderingServer.render_loop_enabled=false
		return
	var material:Material=en.environment.sky.sky_material
	var row:={"name":label,"source_xz_m":[q.x,q.y],"terrain_altitude_m":game.world.altitude_m(p.y),"eye_world_m":LabTrace.vec(eye),"target_world_m":LabTrace.vec(target),"physical_vertical_fov_deg":physical.get_fov(),"physical_focal_mm":physical.frustum_focal_length,"manual_ev100":log(physical.exposure_aperture*physical.exposure_aperture*physical.exposure_shutter_speed*100.0/physical.exposure_sensitivity)/log(2.0),"sun_lux":sun.light_intensity_lux,"shadow_distance":sun.directional_shadow_max_distance,"sky_intensity":en.environment.background_intensity,"sky_type":material.get_class(),"ssao":en.environment.ssao_enabled,"ssil":en.environment.ssil_enabled,"volumetric_fog":en.environment.volumetric_fog_enabled,"width":im.get_width(),"height":im.get_height(),"save_error":err}
	print("ACTUAL SURVEYED DAYLIGHT CAPTURE ",JSON.stringify(row));rows.append(row)
	RenderingServer.render_loop_enabled=false
