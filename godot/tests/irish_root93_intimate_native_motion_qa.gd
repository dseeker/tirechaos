extends SceneTree
## Actual continuous native capture only; no runtime source or game state injection.
## Every exported video frame is a unique actual completed viewport render.
const CHILD := "child_bike"
const PROGRESS := "user://descent_career_v2.cfg"
const WIDTH := 1280
const HEIGHT := 720
const FPS := 30
const COUNT := 120
const MAX_CAPTURE_WALL_USEC := 2100000000
var game:Node3D
var sphere:=SphereShape3D.new()
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func arg(prefix:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):return a.trim_prefix(prefix)
	return ""
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func digest()->String:
	return FileAccess.get_sha256(PROGRESS) if FileAccess.file_exists(PROGRESS) else "absent"

func surface(p:Vector3)->float:
	return CameraSubjectVisibility.surface(game.world,p) if game.world is MountainWorld else FreeExplorePlacement.ground(game.world,Vector2(p.x,p.z))
func cam_node()->Camera3D:return game.get("camera") as Camera3D if "camera" in game else game.get("director") as Camera3D
func cam_rig(cam:Camera3D)->SkateCameraRig:return cam.get("skate") as SkateCameraRig
func is_skate(cam:Camera3D)->bool:
	return (cam is DescentCamera and int(cam.get("shot"))==DescentCamera.Shot.SKATE) or (cam is EverestScaleDirector and int(cam.get("view"))==EverestScaleDirector.View.SKATE)
func camera_snapshot(cam:Camera3D)->Dictionary:return cam.call("director_snapshot") if cam is DescentCamera else cam.call("telemetry")
func actual_radius(cam:Camera3D)->float:return float(cam.get("subject_radius")) if cam is DescentCamera else float(game.get("radius"))
func actual_manual(cam:Camera3D)->int:return int(cam.get("manual")) if cam is DescentCamera else int(cam.get("manual_view"))
func actual_shot(cam:Camera3D)->int:return int(cam.get("shot")) if cam is DescentCamera else int(cam.get("view"))
func hit_ledger()->Dictionary:return game.career_hits.hits if "career_hits" in game else game.hit_ids
func shot_count()->int:return int(game.career_hits.launches) if "career_hits" in game else int(game.launch_serial)
func actual_heading()->float:return rad_to_deg(float(game.get("aim"))) if "aim" in game else float(game.get("heading"))-90.0
func actual_power()->float:return float(game.get("speed")) if "speed" in game else float(game.get("power"))

func actual_sample(tick:int)->Dictionary:
	var owner:=cam_node()
	var cam:=root.get_camera_3d()
	var p:Vector3=game.tire.global_position
	var v:Vector3=game.tire.linear_velocity
	var eye:Vector3=cam.global_position
	var direction:Vector3=-cam.global_basis.z
	var size:=cam.get_viewport().get_visible_rect().size
	var radius:=actual_radius(owner)
	var row:Dictionary={"tick":tick,"tire":vec(p),"velocity":vec(v),"speed_mps":v.length(),"score":game.stage_score,"hits":hit_ledger().size(),"state":game.state,"time_scale":Engine.time_scale,"shot":actual_shot(owner),"manual":actual_manual(owner),"camera":vec(eye),"radius_m":radius,"fov":cam.fov,"pitch":rad_to_deg(atan2(direction.y,Vector2(direction.x,direction.z).length())),"absolute_roll_deg":absf(rad_to_deg(asin(clampf(cam.global_basis.x.normalized().dot(Vector3.UP),-1.0,1.0)))),"active":is_skate(owner) and cam_rig(owner).active,"director":camera_snapshot(owner),"tire_clearance_m":p.y-surface(p)-radius,"ground_normal_y":float(game.world.call("normal_at",p.x,p.z).y),"visibility_override":bool(owner.get("visibility_guard_active")) if owner is EverestScaleDirector else false}
	var space:=cam.get_world_3d().direct_space_state
	sphere.radius=.22
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=sphere;q.transform=Transform3D(Basis.IDENTITY,eye);q.collision_mask=7;q.collide_with_bodies=true;q.collide_with_areas=false
	var near_clearance:=INF
	for x:float in [.0,.5,1.0]:
		for y:float in [.0,.5,1.0]:
			var near_point:=cam.project_position(Vector2(size.x*x,size.y*y),cam.near+.015)
			near_clearance=minf(near_clearance,near_point.y-surface(near_point))
	var ground_hits:=0
	for x:float in [.28,.5,.72]:
		for y:float in [.70,.87]:
			var point:=Vector2(size.x*x,size.y*y)
			var origin:=cam.project_ray_origin(point)
			var ray:=PhysicsRayQueryParameters3D.create(origin,origin+cam.project_ray_normal(point)*80.0,1)
			ray.hit_back_faces=true
			var hit:=space.intersect_ray(ray)
			if not hit.is_empty() and (FreeExplorePlacement.is_ground(game.world,hit.get("collider")) or absf(float(hit.position.y)-surface(hit.position))<.38):ground_hits+=1
	var center:=cam.unproject_position(p)
	var min_uv:=Vector2(INF,INF);var max_uv:=Vector2(-INF,-INF)
	var whole:=true
	for offset:Vector3 in [Vector3.ZERO,Vector3.UP*radius,Vector3.DOWN*radius,Vector3.LEFT*radius,Vector3.RIGHT*radius,Vector3.FORWARD*radius,Vector3.BACK*radius]:
		var probe_point:=p+offset
		var point:=cam.unproject_position(probe_point)
		whole=whole and not cam.is_position_behind(probe_point) and cam.is_position_in_frustum(probe_point)
		min_uv=min_uv.min(point/size);max_uv=max_uv.max(point/size)
	var origin:=p
	origin.y=maxf(origin.y,surface(origin)+.22)
	var los:=PhysicsRayQueryParameters3D.create(origin,eye,1);los.hit_back_faces=true

	# Independent actual collision-cylinder silhouette, including real body
	# spin/wobble/orientation. The enclosing-sphere cardinal-point gate is
	# retained; this additional 64-boundary-point diagnostic is not a waiver.
	var cylinder_shape:CollisionShape3D
	for child in game.tire.get_children():
		if child is CollisionShape3D and child.shape is CylinderShape3D:
			cylinder_shape=child;break
	var cylinder_whole:=false
	var cylinder_height:=0.
	if is_instance_valid(cylinder_shape):
		var cylinder:=cylinder_shape.shape as CylinderShape3D
		row["physical_cylinder_radius_m"]=cylinder.radius
		row["physical_cylinder_width_m"]=cylinder.height
		row["physical_cylinder_axis"]=vec(cylinder_shape.global_basis.y.normalized())
		row["physical_cylinder_axis_to_eye_absdot"]=absf(cylinder_shape.global_basis.y.normalized().dot((eye-p).normalized()))
		var cmin:=Vector2(INF,INF);var cmax:=Vector2(-INF,-INF)
		cylinder_whole=true
		for side:float in [-.5,.5]:
			for i in 32:
				var theta:=TAU*float(i)/32.
				var local:=Vector3(cylinder.radius*cos(theta),cylinder.height*side,cylinder.radius*sin(theta))
				var actual_point:=cylinder_shape.global_transform*local
				var screen_point:=cam.unproject_position(actual_point)
				cmin=cmin.min(screen_point/size);cmax=cmax.max(screen_point/size)
				cylinder_whole=cylinder_whole and cam.is_position_in_frustum(actual_point) and not cam.is_position_behind(actual_point)
		cylinder_height=cmax.y-cmin.y
		row["physical_cylinder_bbox_uv"]=[cmin.x,cmin.y,cmax.x,cmax.y]
	row["physical_cylinder_framed"]=cylinder_whole
	row["physical_cylinder_height_fraction"]=cylinder_height
	row["sphere_clear"]=space.intersect_shape(q,1).is_empty()
	row["near_min_clearance_m"]=near_clearance
	row["actual_eye_m"]=eye.y-surface(eye)
	row["ground_ray_hits"]=ground_hits
	row["ground_ray_total"]=6
	row["center_uv"]=[center.x/size.x,center.y/size.y]
	row["framed"]=cam.is_position_in_frustum(p) and not cam.is_position_behind(p)
	row["sphere_envelope_framed"]=whole
	row["bbox_uv"]=[min_uv.x,min_uv.y,max_uv.x,max_uv.y]
	row["bbox_height_fraction"]=max_uv.y-min_uv.y
	row["los_clear"]=space.intersect_ray(los).is_empty()
	row["actual_view_size"]=[size.x,size.y]
	row["camera_tire_offset"]=vec(eye-p)
	row["canonical_camera"]=vec(owner.global_position)
	row["canonical_basis"]=[vec(owner.global_basis.x),vec(owner.global_basis.y),vec(owner.global_basis.z)]
	row["actual_render_basis"]=[vec(cam.global_basis.x),vec(cam.global_basis.y),vec(cam.global_basis.z)]
	row["actual_proxy_current"]=cam==game.fixed_camera_presentation.proxy and cam.current
	row["actual_owner_current"]=owner.current
	row["actual_pose_epoch"]=game.fixed_camera_presentation.pose_epoch
	return row


func next_render()->void:
	await process_frame
	await RenderingServer.frame_post_draw

func run()->void:
	var out:=arg("--capture-dir=")
	var source:=arg("--source-sha=")
	var clock_flag:=arg("--clock-feature-key=")
	var heading:=arg("--native-heading=").to_int()
	var capture_start:=180 if heading==25 else 0
	var timeline_count:=capture_start+COUNT
	check(heading in [0,25],"predeclared legal career aim")
	check(out!="" and source.length()==40 and clock_flag!="","exact source and explicit clock audit")
	check(OS.get_cmdline_user_args().has("--no-"+clock_flag.replace("_","-")),"explicit clock feature negative present")
	check(not ExperimentalFeatures.runtime_requested(StringName(clock_flag)),"old physics/global scale flag explicitly OFF")
	check(ExperimentalFeatures.runtime_requested(&"impact_fixed_space_gate_review") and OS.get_cmdline_user_args().has("--impact-fixed-space-gate-review"),"exact fixed-space cinematic flag positive")
	check(ExperimentalFeatures.runtime_requested(&"irish_fixed_camera_presentation_review") and SkateCameraRig.ready_enabled() and ExperimentalFeatures.runtime_requested(&"first_career_close_pair_review"),"fixed camera owner, same READY rig and optional exact close-pair positive")
	check(DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus","actual native Forward+ viewport")
	check(digest()=="absent" and not FileAccess.file_exists("user://descent_career_v2.cfg.previous") and not FileAccess.file_exists("user://descent_scores.cfg"),"disposable fresh ordinary profile")
	check(not ExperimentalFeatures.runtime_requested(&"irish_near_meadow_landforms") and not ExperimentalFeatures.runtime_requested(&"irish_opengrass_short_pasture_species_review") and not ExperimentalFeatures.runtime_requested(&"irish_opengrass_rich_near_canopy_review") and not ExperimentalFeatures.runtime_requested(&"irish_natural_film_lighting_review") and not ExperimentalFeatures.runtime_requested(&"irish_dingle_layered_uplands"),"provisional unqualified near/mixed/film/layered visual variants remain OFF")
	check(ExperimentalFeatures.runtime_requested(&"skate_intimate_mount_review") and ExperimentalFeatures.cli_decision(&"skate_intimate_mount_review")==true,"actual independent common 1.85m action mount positive")
	check(SkateCameraRig.handheld_enabled() and ExperimentalFeatures.runtime_requested(&"skate_swept_sidestep_review") and ExperimentalFeatures.runtime_requested(&"skate_all_impact_return_review") and ExperimentalFeatures.runtime_requested(&"skate_airborne_frame_review") and ExperimentalFeatures.runtime_requested(&"skate_reachable_return_review"),"actual combined grounded running and all-return features")
	if failures>0:quit(1);return
	DirAccess.make_dir_recursive_absolute(out)
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game)
	for i in 8:await physics_frame
	check(is_instance_valid(game.world) and is_instance_valid(game.tire) and game.next_gen_career and game.biome==0 and game.state=="READY","actual ordinary Ireland career")
	check(game.career.mode==0 and game.career.selected_id==CHILD and game.career.progress.available_tires()==[CHILD] and not game.career.progress.developer_sandbox,"clean child with no sandbox")
	check(game.career_hits.hits.is_empty() and game.stage_score==0 and is_equal_approx(game.speed,12.) and is_zero_approx(game.aim),"real untouched legal first shot power and aim")
	check(actual_manual(cam_node())==0,"actual default camera, not manual pose")
	check(bool(game.call("_fixed_space_cinematic_gate_enabled")) and bool(game.call("_fixed_camera_presentation_enabled")),"actual clean Irish fixed-space and camera owner runtime eligibility")
	check(game.camera.skate.ready_primed and game.camera.skate.active and absf(game.camera.skate.handheld_ordinary_range_m-1.85)<.001,"actual READY same rig primed at intimate mount")
	if failures>0:quit(2);return
	var ready_start:Vector3=game.tire.global_position
	if heading!=0:game.aim_slider.value=float(heading)
	for i in 120:await physics_frame
	check(absf(actual_heading()-float(heading))<.01 and game.tire.freeze and game.tire.global_position==ready_start and game.stage_score==0,"actual aim input and frozen tire after real READY settle")
	await next_render()
	var ready:=root.get_texture().get_image()
	check(ready.get_width()==WIDTH and ready.get_height()==HEIGHT,"actual viewport dimensions")
	if failures>0:quit(2);return
	var ready_receipt:Dictionary={"source":source,"position":vec(game.tire.global_position),"camera":vec(root.get_camera_3d().global_position),"canonical_camera":vec(cam_node().global_position),"heading_deg":actual_heading(),"power_mps":actual_power(),"actual_radius_m":actual_radius(cam_node()),"actual_sample":actual_sample(0)}
	var event:=InputEventKey.new()
	event.pressed=true;event.keycode=KEY_SPACE;event.echo=false
	game.call("_unhandled_input",event)
	check(game.state=="RUNNING" and not game.tire.freeze and absf(game.tire.linear_velocity.length()-12.)<.12,"actual legal release via Space, no velocity injection")
	if failures>0:quit(2);return
	var start_tick:=Engine.get_physics_frames()
	var start_usec:=Time.get_ticks_usec()
	var buffers:Array[PackedByteArray]=[]
	var rows:Array[Dictionary]=[]
	var last_process:=-1
	var captured_size:=true
	var unique_process:=true
	var first_skate:=false
	var impact_seen:=false
	var after_impact_skate:=false
	var first_impact_frames:=0
	var timeline:Array[Dictionary]=[]
	for i in timeline_count:
		await next_render()
		var timestamp:=Time.get_ticks_usec()
		var process_id:=Engine.get_process_frames()
		unique_process=unique_process and process_id>last_process
		last_process=process_id
		var receipt:=actual_sample(Engine.get_physics_frames()-start_tick)
		receipt["timeline_index"]=i
		receipt["frame_index"]=i-capture_start
		receipt["process_id"]=process_id
		receipt["wall_usec"]=timestamp-start_usec
		var impact:ImpactCinematic=game.impact_cinematic
		var render_cam:=root.get_camera_3d()
		receipt["actual_impact"]=impact.snapshot(render_cam,game.tire.global_position) if impact.active else {"active":false}
		if impact.active and impact.close_pair_review_active:
			var points:=impact.close_pair_target_points
			var target_visible:=not points.is_empty()
			var tmin:=Vector2(INF,INF);var tmax:=Vector2(-INF,-INF);var vs:=render_cam.get_viewport().get_visible_rect().size
			for point:Vector3 in points:
				target_visible=target_visible and render_cam.is_position_in_frustum(point) and not render_cam.is_position_behind(point)
				var uv:=render_cam.unproject_position(point)/vs;tmin=tmin.min(uv);tmax=tmax.max(uv)
			receipt["actual_render_target_mesh_points"]=points.size()
			receipt["actual_render_whole_target"]=target_visible
			receipt["actual_render_target_bbox_uv"]=[tmin.x,tmin.y,tmax.x,tmax.y] if not points.is_empty() else []
			receipt["actual_pair_required"]=impact.paired
			receipt["actual_pair_release_reason"]=impact.close_pair_handoff_reason
		receipt["camera_lens"]=root.get_camera_3d().fov
		receipt["fixed_space_active_step"]=game.fixed_space_cinematic_gate.active_step
		receipt["fixed_space_skipped_steps"]=game.fixed_space_cinematic_gate.skipped_steps
		receipt["fixed_space_world_active"]=PhysicsServer3D.space_is_active(game.get_world_3d().space)
		if receipt.active and not impact_seen:first_skate=true
		if impact.active and (impact.first_career_contact or heading==25):
			impact_seen=true;first_impact_frames+=1
		elif receipt.active and impact_seen:after_impact_skate=true
		timeline.append(receipt.duplicate(true))
		if i<capture_start:
			if Time.get_ticks_usec()-start_usec>=MAX_CAPTURE_WALL_USEC:break
			continue
		var readback_start:=Time.get_ticks_usec()
		receipt["telemetry_usec"]=readback_start-timestamp
		var img:=root.get_texture().get_image()
		captured_size=captured_size and img.get_width()==WIDTH and img.get_height()==HEIGHT
		img.convert(Image.FORMAT_RGB8)
		var pixels:=img.get_data()
		captured_size=captured_size and pixels.size()==WIDTH*HEIGHT*3
		receipt["readback_usec"]=Time.get_ticks_usec()-readback_start
		buffers.append(pixels);rows.append(receipt)
		# Preserve the completed actual buffer before a software render budget can
		# destroy all evidence. This ends capture; it never pauses or resumes gameplay.
		if Time.get_ticks_usec()-start_usec>=MAX_CAPTURE_WALL_USEC:break
	# End gameplay capture before filesystem writes or image/video encoding.
	var end_usec:=Time.get_ticks_usec()
	check(rows.size()==COUNT and buffers.size()==COUNT and unique_process and captured_size,"120 distinct completed 1280x720 RGB render frames, no repeats/injection")
	check(shot_count()==1 and game.tire.global_position.is_finite(),"one ordinary observed legal physical launch")
	check(first_skate and impact_seen and after_impact_skate,"actual Skate before first career impact and observed return")
	if heading==0:check(first_impact_frames>=45 and first_impact_frames<=54,"actual 1.65s first impact occupies 45..54 genuine 30fps visual frames")
	else:check(first_impact_frames>0,"actual alternate route orbit observed before native handheld return clip")
	check((heading!=0 or game.fixed_space_cinematic_gate.skipped_steps>0) and Engine.time_scale==1.0,"actual global scale unchanged; first paired cue has real solver skips")
	check(rows.all(func(r):return r.actual_proxy_current and not r.actual_owner_current),"actual render-only Camera3D current across genuine captured frames")
	var summary:Dictionary={"source":source,"heading_deg":heading,"capture_start":capture_start,"timeline_count":timeline_count,"timeline":timeline,"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"physics_hz":Engine.physics_ticks_per_second,"requested_encoded_fps":FPS,"width":WIDTH,"height":HEIGHT,"frames":rows.size(),"actual_wall_usec":end_usec-start_usec,"wall_budget_exhausted":rows.size()<COUNT,"clock_feature_key":clock_flag,"clock_feature_effective":ExperimentalFeatures.runtime_requested(StringName(clock_flag)),"fixed_space_feature_effective":bool(game.call("_fixed_space_cinematic_gate_enabled")),"fixed_camera_feature_effective":bool(game.call("_fixed_camera_presentation_enabled")),"ready_operator_effective":SkateCameraRig.ready_enabled(),"close_pair_feature_requested":ExperimentalFeatures.runtime_requested(&"first_career_close_pair_review"),"fixed_space_skipped_steps":game.fixed_space_cinematic_gate.skipped_steps,"ready":ready_receipt,"rows":rows,"actual_first_impact_frames":first_impact_frames,"first_skate":first_skate,"impact_seen":impact_seen,"after_impact_skate":after_impact_skate,"score":game.stage_score,"hit_ledger":hit_ledger(),"checks":checks,"failures":failures,"same_physics_across_render_cadence_claim":false,"editorial_accepted":false}
	game.trace.close()
	var raw:=FileAccess.open(out.path_join("actual-frames.rgb"),FileAccess.WRITE)
	if raw==null:quit(2);return
	for buffer in buffers:raw.store_buffer(buffer)
	raw.close()
	ready.save_png(out.path_join("ready.png"))
	var f:=FileAccess.open(out.path_join("capture.json"),FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify(summary));f.close()
	print("ACTUAL_CONTINUOUS_NATIVE_CAPTURE_RESULT ",checks-failures,"/",checks," frames=",rows.size()," actual_impact_frames=",first_impact_frames)
	Engine.time_scale=1.0
	quit(0 if failures==0 else 1)
