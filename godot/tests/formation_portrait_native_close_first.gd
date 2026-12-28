extends SceneTree
## Actual mapped terrain exploration, Performance Car selected through
## the real atlas control and ground-confirmation route. No body/score/geometry
## injection. The same-pose A/B uses actual native viewport rasterization.
## Close-first: previously captured wide images are separate evidence.
## Actual legal wide pose is still witnessed without viewport rendering; no duplicate wide group.
## Headless preflight proves route/depth and state only, never imagery.
const Fit=preload("res://scripts/impact_framing.gd")
var game:Node
var output:=""
var source_sha:=""
var preflight:=false
var stage:=2
var route_id:="dolomite_survey"
const TIRE:=5
const SETTLE_FRAMES:=12
const SAMPLE_FRAMES:=3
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
	return {"physics_camera":physical_state(),"distance_m":game.distance,"formation_seconds":game.camera.formation.elapsed,"formation":game.camera.formation.snapshot(),"lens":game.camera.lens_snapshot(),"actual_attributes":attributes_state(),"actual_fov":game.camera.fov,"bounds_uv":[bounds.position.x,bounds.position.y,bounds.end.x,bounds.end.y],"full_tire":fit.full,"effective_world_camera_attributes":game.camera.attributes==null and game.camera.get_world_3d().camera_attributes==game.world.exposure,"taa_enabled":root.use_taa,"msaa_3d":root.msaa_3d}
# Measure real collision depths in a fixed dense grid. No pixel treatment enters
# region selection: cells are classified by physical camera-space depth first.
func depth_witness()->Dictionary:
	var cam:Camera3D=game.camera;var spec:Dictionary=game.effective_spec()
	var fit:=Fit.projected(cam,game.tire.global_position,game.tire.global_basis,float(spec.radius),float(spec.width))
	var bounds:Rect2=fit.bounds;var focus:float=game.world.exposure.frustum_focus_distance
	var vp:=cam.get_viewport().get_visible_rect().size;var space:=cam.get_world_3d().direct_space_state
	var grid:Array=[];var near:=0;var foreground:=0;var far:=0;var very_far:=0;var min_depth:=INF;var max_depth:=0.0
	for iy in range(7,19):
		for ix in range(3,29):
			var uv:=Vector2((float(ix)+.5)/32.0,(float(iy)+.5)/24.0)
			if bounds.grow(.035).has_point(uv):continue
			var point:=uv*vp;var origin:=cam.project_ray_origin(point);var direction:=cam.project_ray_normal(point)
			var query:=PhysicsRayQueryParameters3D.create(origin,origin+direction*300.0,0xffffffff);query.exclude=[game.tire.get_rid()]
			var hit:=space.intersect_ray(query)
			if hit.is_empty():continue
			var z:float=-cam.to_local(hit.position).z
			if not is_finite(z) or z<=cam.near:continue
			min_depth=minf(min_depth,z);max_depth=maxf(max_depth,z)
			if z<focus*.85:near+=1
			if z<focus*1.05:foreground+=1
			if z>focus*1.6:far+=1
			if z>focus*2.0:very_far+=1
			grid.append([ix,iy,z])
	var a:CameraAttributesPhysical=game.world.exposure
	# Actual Godot 4.8 physical scale and its 64-px shader kernel; this is
	# predicted radius, never an assertion of an observed rendered effect.
	var radius_px:=a.frustum_focal_length*a.frustum_focal_length/(a.exposure_aperture*(focus*1000.0-a.frustum_focal_length))*64.0/5.0
	return {"near_cells":near,"foreground_cells":foreground,"far_cells":far,"very_far_cells":very_far,"near_m":min_depth if is_finite(min_depth) else 0.0,"far_m":max_depth,"grid_width":32,"grid_height":24,"grid_cells":grid,"focus_m":focus,"engine_predicted_infinite_radius_px":radius_px,"subject_height_ratio":bounds.size.y}
func still(name:String)->Dictionary:
	# Simulation is paused by caller. Allow deterministic TAA history to
	# settle equally before all same-pose native optical comparison frames.
	if preflight:
		await process_frame
		return {"rendered":false,"preflight":true}
	RenderingServer.render_loop_enabled=true
	for i in SETTLE_FRAMES:
		await process_frame
		await RenderingServer.frame_post_draw
	var images:Array=[]
	for i in SAMPLE_FRAMES:
		await process_frame
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		if image==null or image.is_empty() or image.get_size()!=Vector2i(1280,720):
			RenderingServer.render_loop_enabled=false
			return {"rendered":false,"error":"invalid viewport"}
		var filename:=name if i==0 else name.trim_suffix(".png")+"-sample-%d.png"%i
		var file:=output.path_join(filename)
		if image.save_png(file)!=OK:
			RenderingServer.render_loop_enabled=false
			return {"rendered":false,"error":"PNG save failed"}
		images.append({"rendered":true,"file":filename,"sha256":FileAccess.get_sha256(file),"resolution":[image.get_width(),image.get_height()]})
	RenderingServer.render_loop_enabled=false
	var first:Dictionary=images[0].duplicate();first.samples=images;first.settle_frames=SETTLE_FRAMES
	return first
func valid_still(row:Dictionary)->bool:
	return bool(row.get("preflight",false)) if preflight else bool(row.get("rendered",false))
func save_partial(name:String,payload:Dictionary)->void:
	var file:=FileAccess.open(output.path_join(name+".json"),FileAccess.WRITE)
	if file==null:
		check(false,"cannot preserve partial actual group "+name);return
	file.store_string(JSON.stringify({"source_sha":source_sha,"partial_only":true,"renderer":RenderingServer.get_current_rendering_method(),"payload":payload},"  "));file.close()
func record_wide_pose()->bool:
	var row:=image_metadata()
	row.image={"rendered":false,"reason":"close-first; existing independent actual wide raw retained"}
	rows.wide=row
	save_partial("wide-pose-telemetry",row)
	check(row.full_tire and row.effective_world_camera_attributes and row.taa_enabled,"actual legal wide camera pose witnessed; no redundant wide render")
	return row.full_tire and row.effective_world_camera_attributes and row.taa_enabled
func capture_close_and_diagnostic(depth:Dictionary)->bool:
	var was_paused:=paused;paused=true
	var before:=physical_state();var original:=attributes_state()
	var a:CameraAttributesPhysical=game.world.exposure
	var live:=image_metadata()
	live.depth=depth
	save_partial("close-pose-before-render",live)
	print("CLOSE_FIRST_GROUP close start ",Time.get_ticks_msec())
	live.image=await still("actual-close.png")
	rows.close=live
	save_partial("actual-close-group",live)
	print("CLOSE_FIRST_GROUP close finish ",Time.get_ticks_msec())
	var still_same:bool=before==physical_state() and original==attributes_state()
	# Same physical frame, same geometry, camera transform, focal length,
	# focus distance, ISO and exposure multiplier. Change aperture only;
	# compensate shutter exactly to preserve real metered scene EV.
	var capture_f9:=9.0
	a.exposure_aperture=capture_f9
	a.exposure_shutter_speed=float(original.shutter_inverse_s)*pow(float(original.aperture_f)/capture_f9,2.0)
	var narrow:=attributes_state()
	save_partial("f9-pose-before-render",{"same_pose_state":before,"attributes":narrow,"depth":depth})
	print("CLOSE_FIRST_GROUP f9 start ",Time.get_ticks_msec())
	var f9_image:=await still("diagnostic-same-pose-f9.png")
	save_partial("actual-f9-group",{"same_pose_state":before,"attributes":narrow,"image":f9_image})
	print("CLOSE_FIRST_GROUP f9 finish ",Time.get_ticks_msec())
	var frozen_f9:bool=before==physical_state() and narrow==attributes_state()
	var invariant:bool=absf(float(narrow.ev100)-float(original.ev100))<.0002 and narrow.focal_mm==original.focal_mm and narrow.focus_m==original.focus_m and narrow.iso==original.iso and narrow.exposure_multiplier==original.exposure_multiplier
	a.exposure_aperture=float(original.aperture_f)
	a.exposure_shutter_speed=float(original.shutter_inverse_s)
	var restored:=attributes_state()
	save_partial("restore-pose-before-render",{"same_pose_state":before,"attributes":restored})
	print("CLOSE_FIRST_GROUP restored start ",Time.get_ticks_msec())
	var repeat:=await still("diagnostic-restored-close.png")
	save_partial("actual-restored-group",{"same_pose_state":before,"attributes":restored,"image":repeat})
	print("CLOSE_FIRST_GROUP restored finish ",Time.get_ticks_msec())
	var exact_restore:bool=before==physical_state() and original==restored and restored==attributes_state()
	paused=was_paused
	rows.close=live
	rows.diagnostic={"same_pose_state":before,"actual_close":original,"actual_f9":narrow,"actual_restored_close":restored,"f9_image":f9_image,"restored_image":repeat,"physical_camera_exact":still_same and frozen_f9 and exact_restore,"ev_invariant":invariant,"diagnostic_not_live_footage":true}
	check(valid_still(live.image) and valid_still(f9_image) and valid_still(repeat) and row_valid(live),"headless same-pose timing preflight, no rendered images" if preflight else "three actual bounded native still captures at the same close pose")
	check(still_same and frozen_f9 and exact_restore and invariant,"actual same physical frame and optics except compensated f-stop; camera/physics/EV exact and restored")
	return still_same and frozen_f9 and exact_restore and invariant and valid_still(live.image) and valid_still(f9_image) and valid_still(repeat)
func row_valid(row:Dictionary)->bool:
	return bool(row.full_tire) and bool(row.effective_world_camera_attributes) and bool(row.taa_enabled) and row.lens.has("formation_optics") and bool(row.lens.formation_optics.conservative_frame_safe)
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-source-sha="):source_sha=a.trim_prefix("--capture-source-sha=")
		if a=="--qa-headless-optics-preflight":preflight=true
		if a=="--portrait-stage=irish":stage=0;route_id="irish_mapped"
	if output.is_empty() or source_sha.length()!=40 or (not preflight and (DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus")) or not FormationOpticPolicy.requested(false,1.0):quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false);settings.set_value("lens_strength",1.0,false);settings.set_value("film_look",false,false)
	# Standard production Free Exploration stage-handoff field, avoiding
	# retaining a redundant initial Irish world during the heavy survey load.
	# The separate discovery fixture already exercised the stage-picker UI.
	set_meta(FreeExplorePlacement.STAGE_META,stage)
	game=load("res://scenes/descent_explore.tscn").instantiate();root.add_child(game);current_scene=game
	await ticks(10)
	var panel:FreeExplorePanel=game.exploration_panel
	panel.tire_picker.choose(TIRE)
	var expected_profile:bool=game.world.regional_profile is IrishMappedTerrain if stage==0 else game.world.regional_profile is DolomiteSurveyTerrain
	check(game.biome==stage and expected_profile and game.world.regional_profile.loaded and not panel.confirm_button.disabled,"actual verified mapped terrain stage and legal atlas placement available: "+route_id)
	if failures>0:quit(3);return
	panel.confirm_button.pressed.emit();await ticks(14)
	check(game.career.read_only and game.career.exploring() and game.career.selected_id=="luxury_car" and not panel.visible and game.state=="READY","actual Performance Car selected/ground checked via public no-record atlas controls")
	if failures>0:quit(4);return
	# Isolate actual engine physical DOF in this diagnostic; existing
	# optical overlay/flare/film shader is not under evaluation here.
	game.lens_effects_enabled=false
	await ticks(30);press(KEY_SPACE);await ticks(12);press(KEY_C);press(KEY_C)
	var initial:Vector3=game.tire.global_position
	var wide_done:=false;var close_done:=false;var continue_frames:=0;var post_distance:=0.0;var active_safe:=0;var candidate_count:=0
	for i in 1120:
		await physics_frame
		if i%60==0:print("CLOSE_FIRST_ROUTE tick=",i," logical=",game.camera.formation.elapsed," distance=",game.distance," wall_msec=",Time.get_ticks_msec()," render_loop=",RenderingServer.render_loop_enabled)
		if game.state!="RUNNING":break
		var lens:Dictionary=game.camera.lens_snapshot()
		if not lens.has("formation_optics"):continue
		var op:Dictionary=lens.formation_optics
		if bool(op.conservative_frame_safe):active_safe+=1
		if not wide_done and bool(op.wide) and float(lens.focal_mm)<29.5 and float(lens.aperture_f)>8.5:
			wide_done=record_wide_pose();print("ACTUAL_WIDE_POSE_TELEMETRY ",JSON.stringify(rows.wide))
			if not wide_done:break
		if not close_done and i>=800 and i%6==0 and float(lens.focal_mm)>52.0 and float(lens.aperture_f)<3.8 and float(game.camera.formation.elevation_deg)<22.0:
			var depth:=depth_witness();candidate_count+=1
			print("PORTRAIT_GEOMETRY ",i," near=",depth.near_cells," foreground=",depth.foreground_cells," far2=",depth.very_far_cells," depth_min=",depth.near_m," depth_max=",depth.far_m," radius=",depth.engine_predicted_infinite_radius_px," subject=",depth.subject_height_ratio," focal=",lens.focal_mm)
			var eligible:bool=depth.near_cells>=3 and depth.very_far_cells>=30 and depth.engine_predicted_infinite_radius_px>=3.3 and depth.subject_height_ratio>=.42
			# Lower-memory mapped Irish route has a large close tire and
			# textured ground near focus, not a deliberately defocused prop.
			if stage==0:eligible=depth.foreground_cells>=16 and depth.very_far_cells>=14 and depth.engine_predicted_infinite_radius_px>=4.8 and depth.subject_height_ratio>=.48
			if eligible:
				close_done=await capture_close_and_diagnostic(depth);print("ACTUAL_PORTRAIT_CLOSE_FRAME ",JSON.stringify(rows.close))
				if not close_done:break
		if wide_done and close_done:
			if continue_frames==0:post_distance=game.distance
			continue_frames+=1
			if continue_frames>=120:break
	check(wide_done and close_done and active_safe>120,"actual manual Formation visited both real wide and close lens poses")
	check(game.state=="RUNNING" and continue_frames>=120 and game.distance>post_distance+3.0 and game.tire.global_position.distance_to(initial)>20.0,"actual physical run resumed after diagnostic, continued moving without body/score injection")
	var f:=FileAccess.open(output.path_join("native-optics-proof.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"schema":2,"close_first":true,"wide_rendered_this_run":false,"existing_actual_wide_artifact":18071096133,"source_sha":source_sha,"rendered":not preflight,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"preflight":preflight,"physical_units":ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units"),"screen_lens_overlay_disabled_for_diagnostic":true,"actual_public_equivalent_inputs":true,"rows":rows,"continued_motion_m":game.distance-post_distance,"score":game.stage_score,"hits":game.impact_count,"checks":checks,"failures":failures,"actual_mapped_stage":route_id,"actual_production_scene_handoff":true,"actual_legal_tire_id":game.career.selected_id,"taasettled_frames":SETTLE_FRAMES,"samples_each":SAMPLE_FRAMES,"candidate_count":candidate_count,"no_record_profile":game.career.read_only and game.career.exploring()},"  "));f.close()
	print("FORMATION NATIVE OPTICS QA ",checks," assertions, ",failures," failures")
	game.trace.close();game.queue_free();await ticks(3);quit(0 if failures==0 else 1)
