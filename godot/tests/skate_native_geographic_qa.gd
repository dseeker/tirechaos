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

	var rig:SkateCameraRig=g.director.skate if geographic() else (g.camera.skate if scene_id=="tire_lab" else g.skate)
	var sampled:=0;var framed:=0;var low:=0;var safe:=0;var captured_low:=false;var safety_exceptions:=0;var max_continuous_step:=0.0
	for i in 180:
		await physics_frame
		if scene_id=="avalanche" and is_instance_valid(g.formation_subject):body=g.formation_subject
		if not rig.active or rig.last.is_empty():continue
		sampled+=1;framed+=int(bool(rig.last.framed));safe+=int(bool(rig.last.camera_sphere_clear))
		var near_now:=float(rig.last.ground_eye_m)<1.3 and float(rig.last.ground_eye_m)>=.27
		low+=int(near_now);safety_exceptions+=int(bool(rig.last.safety))
		if not str(rig.last.strategy).begins_with("emergency") and rig.last.strategy not in ["initial_mount","sphere_overlap_guard"]:max_continuous_step=maxf(max_continuous_step,float(rig.last.camera_step_m))
		if near_now and not captured_low and bool(rig.last.framed):
			paused=true
			var low_before:=snapshot()
			RenderingServer.render_loop_enabled=true;await drawn()
			var low_im:=root.get_texture().get_image()
			check(low_im!=null and not low_im.is_empty() and low_im.save_png(out.path_join("actual-near-ground-skate.png"))==OK and snapshot()==low_before,"actual near-ground live frame and unchanged state")
			paused=false;RenderingServer.render_loop_enabled=false;captured_low=true
	check(sampled>60 and framed>sampled*.90 and low>sampled*.55 and safe==sampled,"real default Skate ground-relative and actual tire framed")
	check(rig.emergency_cuts<=3 and max_continuous_step<1.6,"no routine unsafe camera jumps in actual rolling view")
	paused=true
	var physical_before:=snapshot()
	RenderingServer.render_loop_enabled=true
	await drawn()
	var im:=root.get_texture().get_image()
	check(im!=null and not im.is_empty() and im.save_png(out.path_join("actual-default-skate.png"))==OK,"actual native default Skate framebuffer")
	check(snapshot()==physical_before,"same true body/score/camera during screenshot")
	paused=false;RenderingServer.render_loop_enabled=false
	key(KEY_C,3 if scene_id=="tire_lab" else 1)
	await ticks(20)
	if geographic():check(g.director.formation_enabled,"real C formation selection")
	elif scene_id=="avalanche":check(g.camera_view==1,"real manual storm formation selection")
	elif scene_id=="tire_lab":check(g.camera.view==LabCamera.View.FORMATION,"real lab formation selection")
	else:check(g.drone_enabled,"real C formation selection")
	var row:Dictionary={"mode":scene_id,"actual_player_launch":true,"actual_motion_m":observed_motion,"samples":sampled,"framed":framed,"low":low,"sphere_safe":safe,"safety_exceptions":safety_exceptions,"emergency_cuts":rig.emergency_cuts,"max_continuous_step_m":max_continuous_step,"actual_low_screenshot":captured_low,"physical":physical_before,"source_sha":source}
	var f:=FileAccess.open(out.path_join("skate-mode-review.json"),FileAccess.WRITE);f.store_string(JSON.stringify(row,"  "))
	print("ACTUAL MODE SKATE ",JSON.stringify(row))
	quit(1 if failures>0 else 0)
