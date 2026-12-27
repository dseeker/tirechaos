extends SceneTree
# Actual current career source, same legal launch both arms. No body pose,
# velocity, target, contact or scoring mutation. Camera-only C input.
const Runtime=preload("res://scripts/career_runtime.gd")
const N:=120
var output:=""
var source_sha:=""
var g:Node3D
var rows:Array[Dictionary]=[]
var sphere:=SphereShape3D.new()
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func press_c(n:int=1)->void:
	for i in n:
		var e:=InputEventKey.new();e.pressed=true;e.keycode=KEY_C
		g._unhandled_input(e)
func sphere_clear(cam:Camera3D)->bool:
	sphere.radius=.16
	var q:=PhysicsShapeQueryParameters3D.new();q.shape=sphere;q.transform=Transform3D(Basis.IDENTITY,cam.global_position);q.collision_mask=1
	return cam.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()
func capture(i:int)->bool:
	var cam:DescentCamera=g.camera
	var p:Vector3=g.tire.global_position
	var v:Vector3=g.tire.linear_velocity
	var img:=root.get_texture().get_image()
	if img==null or img.is_empty() or img.get_size()!=Vector2i(1280,720):return false
	var name:="frame_%04d.png"%i
	if img.save_png(output.path_join(name))!=OK:return false
	var r:float=g.effective_spec().radius
	var projected:=cam.unproject_position(p).distance_to(cam.unproject_position(p+cam.global_basis.x*r))*2.
	var full:=true
	for point in [p+cam.global_basis.x*r,p-cam.global_basis.x*r,p+cam.global_basis.y*r,p-cam.global_basis.y*r]:
		full=full and cam.is_position_in_frustum(point)
	var tele:=cam.formation.snapshot()
	var row:Dictionary={"frame":i,"tire":LabTrace.vec(p),"velocity":LabTrace.vec(v),"spin":LabTrace.vec(g.tire.angular_velocity),"score":g.stage_score,"hits":g.career_hits.hits.size(),"state":g.state,"simulation_s":g.time,"camera":LabTrace.vec(cam.global_position),"camera_direction":LabTrace.vec(-cam.global_basis.z),"mode":DescentCamera.LABELS[cam.shot],"manual":cam.manual,"time_scale":Engine.time_scale,"framed":cam.is_position_in_frustum(p),"full_tire":full,"diameter_px":projected,"ground_clearance":cam.global_position.y-g.world.height(cam.global_position.x,cam.global_position.z),"sphere_clear":sphere_clear(cam),"actual_single_output":root.get_camera_3d()==cam,"formation":tele,"lens":cam.lens_snapshot(),"sha256":FileAccess.get_sha256(output.path_join(name))}
	rows.append(row)
	if i%10==0:print("ACTUAL FORMATION ",JSON.stringify(row))
	return true
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-source-sha="):source_sha=a.trim_prefix("--capture-source-sha=")
	if output.is_empty() or source_sha.length()!=40 or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false);settings.set_value("film_look",false,false);settings.set_value("contact_shadows",false,false)
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(6)
	g.career.read_only=true
	for i in 6:
		g.career.progress.clean_stars[i]=3
		g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(1,Runtime.Progress.Mode.CAREER):quit(3);return
	g._select_tire(6);await ticks(6)
	g.aim_slider.value=0.0;g.power_slider.value=g.power_slider.max_value
	if g.camera.manual!=0 or g.state!="READY":printerr("Expected usual fixed-eye READY");quit(4);return
	var ready:Dictionary={"camera":LabTrace.vec(g.camera.global_position),"tire":LabTrace.vec(g.tire.global_position),"manual":g.camera.manual,"ready_telemetry":g.camera.ground_eye_last.duplicate(true)}
	press_c(2);await ticks(2)
	if g.camera.manual!=DescentCamera.Shot.FORMATION:printerr("Actual C selection failed");quit(5);return
	var p:Vector3=g.tire.global_position
	g.launch();await ticks(2)
	var initial:Dictionary={"position":LabTrace.vec(p),"velocity":LabTrace.vec(g.tire.linear_velocity),"tire_id":g.career.selected_id,"mass_kg":g.tire.mass,"power":g.power_slider.value,"heading":g.aim_slider.value,"normal_legal_launch":true}
	RenderingServer.render_loop_enabled=true
	for i in N:
		await process_frame
		await RenderingServer.frame_post_draw
		if g.state!="RUNNING" or not capture(i):printerr("Actual run/capture terminated ",i," ",g.state);quit(6);return
	var requested:=("--camera-cameraman-formation" in OS.get_cmdline_user_args()) and not ("--no-camera-cameraman-formation" in OS.get_cmdline_user_args())
	settings.set_value("reduce_motion",true,false);await ticks(8);await process_frame
	var comfort:Dictionary=g.camera.formation.snapshot()
	if comfort.backend!="legacy" or g.camera.manual!=DescentCamera.Shot.FORMATION or root.get_camera_3d()!=g.camera:printerr("Reduced motion failed existing manual formation fallback ",comfort);quit(7);return
	settings.set_value("reduce_motion",false,false)
	press_c();await ticks(8)
	var manual_return:Dictionary={"actual_manual":g.camera.manual,"actual_mode":DescentCamera.LABELS[g.camera.shot],"formation":g.camera.formation.snapshot(),"one_output":root.get_camera_3d()==g.camera}
	if manual_return.actual_manual==DescentCamera.Shot.FORMATION or manual_return.formation.active or not manual_return.one_output:printerr("Actual manual change not respected ",manual_return);quit(8);return
	var f:=FileAccess.open(output.path_join("actual-formation.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"source_sha":source_sha,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"fps":30,"requested":requested,"ready":ready,"initial":initial,"rows":rows,"comfort_fallback":comfort,"actual_manual_return":manual_return},"\t"))
	f.close();g.trace.close();quit(0)
