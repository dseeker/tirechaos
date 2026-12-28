extends SceneTree
## Actual game Formation optics visual review. Normal public-equivalent
## Space/C release, no body/score/geometry injection. Native stills use the
## real viewport; a paused same-pose aperture diagnostic is clearly separate
## from the live close/wide frames. Headless preflight never claims imagery.
const Fit=preload("res://scripts/impact_framing.gd")
var game:Node
var output:=""
var source_sha:=""
var preflight:=false
var rows:Dictionary={}
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func press(key:Key)->void:
	var input:=InputEventKey.new();input.pressed=true;input.keycode=key;game._unhandled_input(input)
func physical_state()->Array:
	return [LabTrace.vec(game.tire.global_position),LabTrace.vec(game.tire.linear_velocity),LabTrace.vec(game.tire.angular_velocity),LabTrace.vec(game.camera.global_position),LabTrace.vec(game.camera.global_basis.x),LabTrace.vec(game.camera.global_basis.y),LabTrace.vec(game.camera.global_basis.z),game.stage_score,game.impact_count,game.state,Engine.time_scale]
func attributes_state()->Dictionary:
	var a:CameraAttributesPhysical=game.world.exposure
	return {"focal_mm":a.frustum_focal_length,"focus_m":a.frustum_focus_distance,"aperture_f":a.exposure_aperture,"shutter_inverse_s":a.exposure_shutter_speed,"iso":a.exposure_sensitivity,"exposure_multiplier":a.exposure_multiplier,"ev100":log(a.exposure_aperture*a.exposure_aperture*a.exposure_shutter_speed*100.0/maxf(a.exposure_sensitivity,.01))/log(2.0)}
func image_metadata()->Dictionary:
	var spec:Dictionary=game.effective_spec()
	var fit:=Fit.projected(game.camera,game.tire.global_position,game.tire.global_basis,float(spec.radius),float(spec.width))
	var bounds:Rect2=fit.bounds
	return {"physics_camera":physical_state(),"distance_m":game.distance,"formation_seconds":game.camera.formation.elapsed,"formation":game.camera.formation.snapshot(),"lens":game.camera.lens_snapshot(),"actual_attributes":attributes_state(),"actual_fov":game.camera.fov,"bounds_uv":[bounds.position.x,bounds.position.y,bounds.end.x,bounds.end.y],"full_tire":fit.full}
func still(name:String)->Dictionary:
	# Simulation is paused by caller. Allow deterministic TAA history to
	# settle equally before all same-pose native optical comparison frames.
	if preflight:
		await process_frame
		return {"rendered":false,"preflight":true}
	RenderingServer.render_loop_enabled=true
	for i in 6:
		await process_frame
		await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	RenderingServer.render_loop_enabled=false
	if image==null or image.is_empty() or image.get_size()!=Vector2i(1280,720):
		printerr("Actual capture resolution invalid: ",image.get_size() if image else Vector2i.ZERO)
		return {"rendered":false,"error":"invalid viewport"}
	var file:=output.path_join(name)
	if image.save_png(file)!=OK:return {"rendered":false,"error":"PNG save failed"}
	return {"rendered":true,"file":name,"sha256":FileAccess.get_sha256(file),"resolution":[image.get_width(),image.get_height()]}
func valid_still(row:Dictionary)->bool:
	return bool(row.get("preflight",false)) if preflight else bool(row.get("rendered",false))
func capture_wide()->bool:
	var was_paused:=paused;paused=true
	var before:=physical_state();var opt:=attributes_state()
	var row:=image_metadata()
	row.image=await still("actual-wide.png")
	var same:bool=before==physical_state() and opt==attributes_state()
	paused=was_paused
	rows.wide=row
	check(valid_still(row.image) and same and row.full_tire,"headless wide preflight, no image, frozen physics/camera/attributes" if preflight else "actual wide frame capture, unchanged frozen physics/camera/attributes")
	return valid_still(row.image) and same
func capture_close_and_diagnostic()->bool:
	var was_paused:=paused;paused=true
	var before:=physical_state();var original:=attributes_state()
	var a:CameraAttributesPhysical=game.world.exposure
	var live:=image_metadata()
	live.image=await still("actual-close.png")
	var still_same:bool=before==physical_state() and original==attributes_state()
	# Same physical frame, same geometry, camera transform, focal length,
	# focus distance, ISO and exposure multiplier. Change aperture only;
	# compensate shutter exactly to preserve real metered scene EV.
	var capture_f9:=9.0
	a.exposure_aperture=capture_f9
	a.exposure_shutter_speed=float(original.shutter_inverse_s)*pow(float(original.aperture_f)/capture_f9,2.0)
	var narrow:=attributes_state()
	var f9_image:=await still("diagnostic-same-pose-f9.png")
	var frozen_f9:bool=before==physical_state() and narrow==attributes_state()
	var invariant:bool=absf(float(narrow.ev100)-float(original.ev100))<.0002 and narrow.focal_mm==original.focal_mm and narrow.focus_m==original.focus_m and narrow.iso==original.iso and narrow.exposure_multiplier==original.exposure_multiplier
	a.exposure_aperture=float(original.aperture_f)
	a.exposure_shutter_speed=float(original.shutter_inverse_s)
	var restored:=attributes_state()
	var repeat:=await still("diagnostic-restored-close.png")
	var exact_restore:bool=before==physical_state() and original==restored and restored==attributes_state()
	paused=was_paused
	rows.close=live
	rows.diagnostic={"same_pose_state":before,"actual_close":original,"actual_f9":narrow,"actual_restored_close":restored,"f9_image":f9_image,"restored_image":repeat,"physical_camera_exact":still_same and frozen_f9 and exact_restore,"ev_invariant":invariant,"diagnostic_not_live_footage":true}
	check(valid_still(live.image) and valid_still(f9_image) and valid_still(repeat) and row_valid(live),"headless same-pose timing preflight, no rendered images" if preflight else "three actual bounded native still captures at the same close pose")
	check(still_same and frozen_f9 and exact_restore and invariant,"actual same physical frame and optics except compensated f-stop; camera/physics/EV exact and restored")
	return still_same and frozen_f9 and exact_restore and invariant and valid_still(live.image) and valid_still(f9_image) and valid_still(repeat)
func row_valid(row:Dictionary)->bool:
	return bool(row.full_tire) and row.lens.has("formation_optics") and bool(row.lens.formation_optics.conservative_frame_safe)
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-source-sha="):source_sha=a.trim_prefix("--capture-source-sha=")
		if a=="--qa-headless-optics-preflight":preflight=true
	if output.is_empty() or source_sha.length()!=40 or (not preflight and (DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus")) or not FormationOpticPolicy.requested(false,1.0):quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false);settings.set_value("lens_strength",1.0,false);settings.set_value("film_look",false,false)
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	await ticks(10);game.career.read_only=true
	# Isolate actual engine physical DOF in this diagnostic; existing
	# optical overlay/flare/film shader is not under evaluation here.
	game.lens_effects_enabled=false
	await ticks(30);press(KEY_SPACE);await ticks(12);press(KEY_C);press(KEY_C)
	var initial:Vector3=game.tire.global_position
	var wide_done:=false;var close_done:=false;var continue_frames:=0;var post_distance:=0.0;var active_safe:=0
	for i in 1500:
		await physics_frame
		if game.state!="RUNNING":break
		var lens:Dictionary=game.camera.lens_snapshot()
		if not lens.has("formation_optics"):continue
		var op:Dictionary=lens.formation_optics
		if bool(op.conservative_frame_safe):active_safe+=1
		if not wide_done and bool(op.wide) and float(lens.focal_mm)<29.5 and float(lens.aperture_f)>8.5:
			wide_done=await capture_wide();print("ACTUAL_WIDE_FRAME ",JSON.stringify(rows.wide))
			if not wide_done:break
		if not close_done and float(lens.focal_mm)>47.0 and float(lens.aperture_f)<4.2 and float(game.camera.formation.elevation_deg)<28.0:
			close_done=await capture_close_and_diagnostic();print("ACTUAL_CLOSE_FRAME ",JSON.stringify(rows.close))
			if not close_done:break
		if wide_done and close_done:
			if continue_frames==0:post_distance=game.distance
			continue_frames+=1
			if continue_frames>=240:break
	check(wide_done and close_done and active_safe>120,"actual manual Formation visited both real wide and close lens poses")
	check(game.state=="RUNNING" and continue_frames>=240 and game.distance>post_distance+3.0 and game.tire.global_position.distance_to(initial)>20.0,"actual physical run resumed after diagnostic, continued moving without body/score injection")
	var f:=FileAccess.open(output.path_join("native-optics-proof.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"schema":1,"source_sha":source_sha,"rendered":not preflight,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"preflight":preflight,"physical_units":ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units"),"screen_lens_overlay_disabled_for_diagnostic":true,"actual_public_equivalent_inputs":true,"rows":rows,"continued_motion_m":game.distance-post_distance,"score":game.stage_score,"hits":game.impact_count,"checks":checks,"failures":failures},"  "));f.close()
	print("FORMATION NATIVE OPTICS QA ",checks," assertions, ",failures," failures")
	game.trace.close();game.queue_free();await ticks(3);quit(0 if failures==0 else 1)
