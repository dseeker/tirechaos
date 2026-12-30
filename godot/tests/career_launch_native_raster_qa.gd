extends SceneTree
## Actual native Forward+ capture of the ordinary READY screen. QA only.
## No forced gameplay state, camera, stage, physics, or settings writes.
func _initialize()->void:call_deferred("run")
func v3(v:Vector3)->Array:return [v.x,v.y,v.z]
func rect(c:Control)->Array:
	var r:=c.get_global_rect();return [r.position.x,r.position.y,r.size.x,r.size.y]
func die(message:String)->void:
	printerr("NATIVE LAUNCH RASTER RED "+message);quit(1)
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var out:=""
	for a in args:
		if a.begins_with("--launch-native-raster-output="):out=a.trim_prefix("--launch-native-raster-output=")
	if not args.has("--execute-launch-native-raster") or not args.has("--v04-world-preview") or out.is_empty() or DirAccess.dir_exists_absolute(out):die("guard/output");return
	if OS.has_feature("web") or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":die("actual native renderer missing");return
	if DirAccess.make_dir_recursive_absolute(out)!=OK:die("output create");return
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_size=Vector2i(1600,900);root.size=Vector2i(1600,900)
	for i in 12:await process_frame
	if change_scene_to_file("res://scenes/descent_next_gen.tscn")!=OK:die("scene");return
	await scene_changed
	var g:Node3D=current_scene
	for f in 1800:
		await process_frame
		if is_instance_valid(g.tire) and g.state=="READY":break
	for f in 24:await process_frame
	if not is_instance_valid(g.tire) or g.state!="READY" or not g.tire.freeze or g.run_id!=0:die("ordinary READY");return
	var expect:=args.has("--career-launch-instrument") and not args.has("--no-career-launch-instrument")
	if g.career_launch_review_active()!=expect:die("actual requested owner");return
	var setting:Node=root.get_node("PlayerSettings")
	if int(setting.values.quality)!=2 or not is_equal_approx(root.scaling_3d_scale,1.0) or Engine.physics_ticks_per_second!=120:die("actual source quality/physics");return
	var view:=root.get_visible_rect();var dock:Control=g.launch_controls
	if not view.encloses(dock.get_global_rect()) or not view.encloses(g.launch_button.get_global_rect()) or g.launch_button.disabled:die("actual visible launch bounds");return
	var targets:Array[Dictionary]=[]
	for n in dock.find_children("*","Control",true,false):
		if not n.is_visible_in_tree() or not (n is BaseButton or n is HSlider):continue
		targets.append({"name":String(n.name),"type":n.get_class(),"rect":rect(n)})
	if expect:
		var inst:CareerLaunchInstrument=g.career_launch_instrument
		for c in [inst.angle,inst.power]:
			if not c.is_visible_in_tree() or not view.encloses(c.get_global_rect()):die("instrument control missing");return
			targets.append({"name":String(c.name),"type":c.get_class(),"rect":rect(c)})
		if inst.angle.source!=g.aim_slider or inst.power.source!=g.power_slider:die("original Range identity");return
	var cam:=root.get_camera_3d()
	if not is_instance_valid(cam):die("live camera missing");return
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	if image==null or image.is_empty() or image.get_size()!=Vector2i(1600,900):die("actual frame dimensions");return
	var png:=out.path_join("ready.png")
	if image.save_png(png)!=OK:die("actual png save");return
	var file:=FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	if file==null:die("report save");return
	var report:Dictionary={"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"engine":Engine.get_version_info(),"actual_native_frame":true,"physical_gpu_qualified":false,"source":"708779b1722361b183d21cf76e4df4b8e1beba06","quality":setting.values.quality,"render_scale":root.scaling_3d_scale,"physics_hz":Engine.physics_ticks_per_second,"scene":g.scene_file_path,"state":g.state,"run":g.run_id,"shots":g.shots,"score":g.stage_score,"career_hits":g.career_hits.hits.size(),"tire":g.career.selected_id,"tire_pose":v3(g.tire.global_position),"tire_frozen":g.tire.freeze,"camera_pose":v3(cam.global_position),"camera_basis":[v3(cam.global_basis.x),v3(cam.global_basis.y),v3(cam.global_basis.z)],"camera_fov":cam.fov,"aim":g.aim_slider.value,"power":g.power_slider.value,"instrument":expect,"dock_rect":rect(dock),"launch_rect":rect(g.launch_button),"view_size":[view.size.x,view.size.y],"targets":targets,"png_sha256":FileAccess.get_sha256(png),"png_size":[image.get_width(),image.get_height()]}
	file.store_string(JSON.stringify(report,"  "));file.close()
	print("NATIVE LAUNCH RASTER ACTUAL ",JSON.stringify(report));quit(0)
