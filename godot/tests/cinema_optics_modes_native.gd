extends SceneTree
# Actual entry point and real public controls, one mode per process.
# No target/contact/score injection; prior-history only for geographic access.
var scene_id:=""
var out:=""
var source:=""
var g:Node3D
var cam:Camera3D
var body:RigidBody3D
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func drawn()->void:
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
func key(code:Key,n:int=1)->void:
	for i in n:
		var e:=InputEventKey.new();e.keycode=code;e.pressed=true
		if scene_id=="everest_nextgen_stage":g.call("_input",e)
		elif g.has_method("_unhandled_key_input"):g.call("_unhandled_key_input",e)
		else:g.call("_unhandled_input",e)
func geographic()->bool:return scene_id in ["swiss_nextgen_stage","everest_nextgen_stage"]
func choose_body()->RigidBody3D:
	if scene_id=="avalanche":
		return g.active[0] if not g.active.is_empty() else null
	if scene_id in ["tire_bowling","tire_curling"]:return g.active_tire
	return g.tire if is_instance_valid(g.tire) and g.tire is RigidBody3D else null
func snapshot()->Dictionary:
	var d:={"tire_position":LabTrace.vec(body.global_position),"velocity":LabTrace.vec(body.linear_velocity),"spin":LabTrace.vec(body.angular_velocity),"camera_position":LabTrace.vec(cam.global_position),"camera_direction":LabTrace.vec(-cam.global_basis.z),"fov":cam.fov,"tire_framed":cam.is_position_in_frustum(body.global_position)}
	for k in ["state","phase","score","stage_score","bowling_score","physical_hits","hit_ids","hits","roll_index","run_id","shot","path_length"]:
		if k in g:
			var v:Variant=g.get(k)
			if v is int or v is float or v is String or v is Dictionary:d[k]=v.duplicate(true) if v is Dictionary else v
	return d
func launch()->void:
	if geographic():
		var p:=CareerProgress.new()
		var n:=4 if scene_id=="swiss_nextgen_stage" else 5
		for i in n:
			p.clean_stars[i]=2
			p.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
		p.selected_tire="suv" if n==4 else "tractor"
		g.use_profile(p,CareerProgress.Mode.CAREER,true)
		await ticks(6)
		check(g.state=="READY","actual legal read-only prior-history profile")
		if n==4:
			check(g.select_release(3),"genuine optional Swiss ridge")
			await ticks(3)
		check(g.launch(14.0 if n==4 else 10.0,225.0 if n==4 else 90.0),"actual geographic launch")
	elif scene_id=="avalanche":
		g.tire_count=100;g.pattern=1
		check(g.begin(false),"actual ordinary 100 tyre storm release")
	elif scene_id=="everest_true_scale":
		g.launch(14.0,90.0)
	elif scene_id=="tire_lab":
		g.launch()
	else:
		if "power_slider" in g:g.power_slider.value=8.0
		elif "power" in g:g.power=8.0
		if scene_id=="ring_toss":g.extra_slider.value=42.0
		check(g.launch(),"actual standalone player-selected legal launch")
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):scene_id=a.trim_prefix("--scene=")
		if a.begins_with("--capture-dir="):out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
	if scene_id.is_empty() or out.is_empty() or source.length()!=40 or DisplayServer.get_name()=="headless":quit(2);return
	var method:=RenderingServer.get_current_rendering_method()
	var rd:=RenderingServer.get_rendering_device()
	if method!="forward_plus" or rd==null:quit(3);return
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false);settings.set_value("contact_shadows",false,false)
	g=load("res://scenes/"+scene_id+".tscn").instantiate();root.add_child(g);await ticks(6)
	cam=g.director if geographic() else g.camera
	var fx:CinematicLensFX=g.lens_fx
	check(is_instance_valid(fx) and fx.allowed and not fx.rect.visible,"native optics default enabled but aim/build/planning geometry clean")
	if not is_instance_valid(fx):quit(4);return
	await launch()
	var initial:=Vector3.INF
	for i in 5000:
		await physics_frame
		body=choose_body()
		if not is_instance_valid(body):continue
		if not initial.is_finite():initial=body.global_position
		if initial.distance_to(body.global_position)>.7 and fx.rect.visible:break
	check(is_instance_valid(body) and initial.is_finite() and initial.distance_to(body.global_position)>.7 and fx.rect.visible,"actual moving physical subject and real integrated optical pass")
	if not is_instance_valid(body) or not fx.rect.visible:quit(5);return
	var observed_motion:=initial.distance_to(body.global_position)
	if scene_id!="everest_true_scale":
		key(KEY_C,3 if scene_id=="tire_lab" else 1)
		await ticks(20)
		if geographic():check(g.director.formation_enabled,"real C formation selection")
		elif scene_id=="avalanche":
			check(g.camera_view==1,"real manual storm formation selection")
			if is_instance_valid(g.formation_subject):body=g.formation_subject
		elif scene_id=="tire_lab":check(g.camera.view==LabCamera.View.FORMATION,"real lab formation selection")
		else:check(g.drone_enabled,"real C formation selection")
	if not is_instance_valid(body):quit(6);return
	var saved_profile:=fx.last_profile
	var light_root:=fx.sun_world
	var terrain:=fx.sun_terrain
	key(KEY_L)
	check(not fx.allowed and not fx.rect.visible,"actual L immediate clear through mode input")
	key(KEY_L)
	check(fx.allowed,"actual L restores session option")
	await ticks(15)
	check(fx.rect.visible,"mode's real update path restores optical pass")
	if not is_instance_valid(body):quit(6);return
	var old_pause:=paused;paused=true
	var physical_before:=snapshot()
	fx.clear()
	RenderingServer.render_loop_enabled=true
	await drawn()
	var im:=root.get_texture().get_image()
	var off_path:=out.path_join("optics-off.png")
	check(im!=null and not im.is_empty() and im.save_png(off_path)==OK,"actual native optics-off framebuffer")
	fx.refresh_scene(.12,saved_profile,cam,light_root,terrain)
	fx.probe_sun()
	for i in 12:fx.refresh_scene(.12,saved_profile,cam,light_root,terrain)
	var optics:=fx.snapshot()
	await drawn()
	var after:=root.get_texture().get_image()
	var on_path:=out.path_join("optics-on.png")
	check(after!=null and not after.is_empty() and after.get_size()==im.get_size() and after.save_png(on_path)==OK,"actual native optics-on framebuffer")
	check(snapshot()==physical_before and optics.visible,"same frozen body/camera/score and optical change only")
	if scene_id in ["tire_bowling","tire_curling"]:check(optics.flare==0.0 and optics.dirt==0.0,"indoor arena never invents solar flare")
	settings.set_value("reduce_motion",true,false);fx.refresh_scene(.12,saved_profile,cam,light_root,terrain)
	check(not fx.rect.visible,"actual settings reduce-motion clears common scene pass")
	settings.set_value("reduce_motion",false,false)
	settings.set_value("quality",0,false);fx.refresh_scene(.12,saved_profile,cam,light_root,terrain)
	check(not fx.rect.visible,"actual Performance tier clears common scene pass")
	paused=old_pause
	var row:={"mode":scene_id,"source_sha":source,"renderer":method,"device":rd.get_device_name(),"actual_player_launch":true,"actual_motion_m":observed_motion,"physical":physical_before,"optics":optics,"before_sha256":FileAccess.get_sha256(off_path),"after_sha256":FileAccess.get_sha256(on_path),"width":im.get_width(),"height":im.get_height(),"failures":failures}
	print("ACTUAL MODE OPTICS ",JSON.stringify(row))
	var f:=FileAccess.open(out.path_join("mode-review.json"),FileAccess.WRITE);f.store_string(JSON.stringify(row,"\t")+"\n");f.close()
	quit(1 if failures>0 else 0)
