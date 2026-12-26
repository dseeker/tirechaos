extends SceneTree
## Actual engine view comparison at matched relative map coordinates, not
## the same geology. READY frame uses real player camera/HUD, other frames
## are clearly labeled environment inspection from relative coordinates.
## Tire remains at READY; no heat close-up claim here.
var output:=""
var g:Node3D
var survey:=false
var failures:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(label:String)->void:
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	var rc:=root.get_texture().get_image().save_png(output.path_join(label+".png"))
	failures+=int(rc!=OK)
	print("KILAUEA_VIEW_ACTUAL ",JSON.stringify({"mode":"survey" if survey else "designed","label":label,"save":rc,"camera":LabTrace.vec(g.camera.global_position),"tire":LabTrace.vec(g.tire.global_position),"fov":g.camera.fov,"state":g.state,"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)}))
	RenderingServer.render_loop_enabled=false
func inspect_view(label:String,focus:Vector2,offset:Vector3,fov:float)->void:
	var w:MountainWorld=g.world
	var q:=Vector3(focus.x,w.surface_fx_height(focus.x,focus.y)+.4,focus.y)
	w.sync_region(q,Vector3.ZERO);await ticks(2)
	var eye:=q+offset
	eye.y=maxf(eye.y,w.surface_fx_height(eye.x,eye.z)+4.0)
	g.camera.global_position=eye;g.camera.look_at(q);g.camera.fov=fov
	await snap("inspection-"+label)
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if output.is_empty() or DisplayServer.get_name()=="headless":quit(2);return
	DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	if not g._career_set_stage(3,CareerProgress.Mode.CAREER):quit(3);return
	await ticks(4);g._select_tire(5);await ticks(4)
	survey=g.world.regional_profile is KilaueaSurveyRegion
	if survey!=OS.get_cmdline_user_args().has("--kilauea-survey"):quit(4);return
	g.aim_slider.value=90.0;g.power_slider.value=g.power_slider.max_value;await ticks(4)
	var pose:Transform3D=g.tire.global_transform
	await snap("ready-player-camera")
	if OS.get_cmdline_user_args().has("--ready-only"):
		quit(1 if failures>0 else 0);return
	# Relative visual composition, matched offsets and lenses; distinct
	# geography and absolute elevation are intentionally not A/B same-pose.
	g.set_process(false);g.set_physics_process(false)
	g.camera.set_process(false);g.camera.set_physics_process(false);g.camera.make_current()
	for c in g.find_children("*","CanvasLayer",true,false):c.visible=false
	await inspect_view("rim-overview",Vector2(350,150),Vector3(-430,250,-160),65.)
	await inspect_view("east-wall",Vector2(200,20),Vector3(-75,65,-40),65.)
	await inspect_view("southeast-shelf",Vector2(510,220),Vector3(-60,45,-35),65.)
	await inspect_view("southern-flank",Vector2(120,500),Vector3(-80,55,-70),65.)
	await inspect_view("wide-basin",Vector2(920,460),Vector3(-235,210,-195),57.)
	if g.tire.global_transform!=pose:failures+=1
	print("KILAUEA_VIEW_PROOF ",JSON.stringify({"mode":"survey" if survey else "designed","same_ready_tire":g.tire.global_transform==pose,"views":6,"geography_comparison_not_same_pose":true}))
	quit(1 if failures>0 else 0)
