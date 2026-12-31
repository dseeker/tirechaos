extends SceneTree
## Actual ordinary Ireland career launch via the existing UI and Space handler.
## No tire pose, velocity, collision, score, target or camera pose injection.
const HEADINGS=[-25,0,25]
const PROGRESS="user://descent_career_v2.cfg"
var game:Node3D
var checks:=0
var failures:=0
var sphere:=SphereShape3D.new()

func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1

func args()->Dictionary:
	var opts:Dictionary={"arm":"","heading":0,"out":"","source":"","native":false}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--skate-arm="):opts.arm=a.trim_prefix("--skate-arm=")
		if a.begins_with("--skate-heading="):opts.heading=a.trim_prefix("--skate-heading=").to_int()
		if a.begins_with("--capture-dir="):opts.out=a.trim_prefix("--capture-dir=")
		if a.begins_with("--source-sha="):opts.source=a.trim_prefix("--source-sha=")
		if a=="--native-capture":opts.native=true
	return opts

func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func digest()->String:
	return FileAccess.get_sha256(PROGRESS) if FileAccess.file_exists(PROGRESS) else "absent"

func surface(p:Vector3)->float:return CameraSubjectVisibility.surface(game.world,p)

func actual_sample(tick:int)->Dictionary:
	var cam:DescentCamera=game.camera
	var p:Vector3=game.tire.global_position
	var v:Vector3=game.tire.linear_velocity
	var eye:Vector3=cam.global_position
	var direction:Vector3=-cam.global_basis.z
	var size:=cam.get_viewport().get_visible_rect().size
	var radius:float=cam.subject_radius
	var row:Dictionary={"tick":tick,"tire":vec(p),"velocity":vec(v),"speed_mps":v.length(),"score":game.stage_score,"hits":game.career_hits.hits.size(),"state":game.state,"time_scale":Engine.time_scale,"shot":int(cam.shot),"manual":cam.manual,"camera":vec(eye),"radius_m":radius,"fov":cam.fov,"pitch":rad_to_deg(atan2(direction.y,Vector2(direction.x,direction.z).length())),"absolute_roll_deg":absf(rad_to_deg(asin(clampf(cam.global_basis.x.normalized().dot(Vector3.UP),-1.0,1.0)))),"active":cam.shot==DescentCamera.Shot.SKATE and cam.skate.active,"director":cam.director_snapshot()}
	if not row.active:return row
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
			if not hit.is_empty() and absf(float(hit.position.y)-surface(hit.position))<.38:ground_hits+=1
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
	return row


func frame_safety()->Dictionary:
	var cam:DescentCamera=game.camera
	if cam.shot!=DescentCamera.Shot.SKATE or not cam.skate.active:return {"active":false}
	var eye:=cam.global_position
	var size:=cam.get_viewport().get_visible_rect().size
	var margin:=INF
	for uv:Vector2 in [Vector2.ZERO,Vector2(1,0),Vector2(.5,.5),Vector2(0,1),Vector2.ONE]:
		var point:=cam.project_position(uv*size,cam.near+.015)
		margin=minf(margin,point.y-surface(point))
	sphere.radius=.22
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=sphere;query.transform=Transform3D(Basis.IDENTITY,eye);query.collision_mask=7
	query.collide_with_bodies=true;query.collide_with_areas=false
	var clear:=cam.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()
	return {"active":true,"near_min_m":margin,"sphere_clear":clear}

func run()->void:
	if "--skate-profile-path" in OS.get_cmdline_user_args():
		print("SKATE_PROFILE_PATH "+ProjectSettings.globalize_path("user://"))
		quit(0);return
	var opts:=args()
	check(opts.arm in ["stock","positive","negative","comfort","saved-off"] and int(opts.heading) in HEADINGS and str(opts.out)!="" and str(opts.source).length()==40,"exact one QA arm, heading and output")
	check(digest()=="absent" and not FileAccess.file_exists("user://descent_career_v2.cfg.previous") and not FileAccess.file_exists("user://descent_scores.cfg"),"disposable fresh ordinary career, no old saves")
	check(SkateCameraRig.handheld_enabled()==(opts.arm in ["positive","comfort"]),"actual effective handheld preference/CLI arm")
	if checks!=3 or failures>0:quit(1);return
	var settings_digest:=FileAccess.get_sha256("user://tirechaos-settings.cfg") if FileAccess.file_exists("user://tirechaos-settings.cfg") else "absent"
	if opts.arm in ["comfort","saved-off"]:check(settings_digest!="absent","actual persisted profile loaded")
	DirAccess.make_dir_recursive_absolute(str(opts.out))
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game)
	for i in 5:await physics_frame
	if not is_instance_valid(game.world) or not is_instance_valid(game.tire) or not is_instance_valid(game.camera):check(false,"real scene failed");quit(1);return
	check(game.next_gen_career and game.biome==0 and game.state=="READY" and game.career.mode==0 and game.career.selected_id=="child_bike" and not game.career.progress.developer_sandbox,"actual clean Ireland career READY")
	check(game.career.progress.available_tires()==["child_bike"] and game.stage_score==0 and game.career_hits.hits.is_empty(),"fresh starter only and zero score")
	check(game.camera.reduce_motion==(opts.arm=="comfort"),"actual user motion comfort setting")
	check(game.camera.manual==0 and is_equal_approx(game.speed,12.0) and is_zero_approx(game.aim) and game.launch_button.visible and not game.launch_button.disabled,"actual default camera, aim and power, real visible launch")
	if int(opts.heading)!=0:game.aim_slider.value=float(opts.heading)
	check(is_equal_approx(rad_to_deg(game.aim),float(opts.heading)),"actual aim input")
	var key:=InputEventKey.new();key.pressed=true;key.keycode=KEY_SPACE
	game._unhandled_input(key)
	check(game.state=="RUNNING" and is_equal_approx(game.tire.linear_velocity.length(),12.0),"real launch via Space")
	var start:=Engine.get_physics_frames()
	var native_capture:bool=bool(opts.native)
	check(not native_capture or (DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus"),"native capture uses actual Forward+ viewport")
	var count:=Engine.physics_ticks_per_second*(6 if native_capture else 10)
	var rows:Array[Dictionary]=[]
	var captures:Array[Dictionary]=[]
	var thresholds:Array[int]=[40,75,240,400,560]
	var next_capture:=0
	var last_tick:=-12
	var last_process:=-1
	var safety_frames:=0
	var safety_failures:=0
	var safety_min_near:=INF
	var safety_first_failures:Array[Dictionary]=[]
	while Engine.get_physics_frames()-start<count and game.state=="RUNNING":
		await physics_frame
		var tick:=Engine.get_physics_frames()-start
		var process_id:=Engine.get_process_frames()
		if process_id!=last_process:
			last_process=process_id
			var safety:=frame_safety()
			if safety.active:
				safety_frames+=1
				safety_min_near=minf(safety_min_near,float(safety.near_min_m))
				if not bool(safety.sphere_clear) or float(safety.near_min_m)<.05:
					safety_failures+=1
					if safety_first_failures.size()<16:safety_first_failures.append({"tick":tick,"process_frame":process_id,"witness":safety})
		if tick>=last_tick+12:
			rows.append(actual_sample(tick));last_tick=tick
		if native_capture and next_capture<thresholds.size() and tick>=thresholds[next_capture] and game.camera.shot==DescentCamera.Shot.SKATE and game.camera.skate.active:
			await RenderingServer.frame_post_draw
			var receipt:=actual_sample(Engine.get_physics_frames()-start)
			if not bool(receipt.active):continue
			var img:=root.get_texture().get_image()
			var name:="frame-%02d.png"%next_capture
			var path:=str(opts.out).path_join(name)
			var result:=img.save_png(path)
			check(result==OK and img.get_width()>=1280 and img.get_height()>=720,"actual native PNG "+name)
			receipt["file"]=name
			receipt["png_width"]=img.get_width();receipt["png_height"]=img.get_height()
			captures.append(receipt);next_capture+=1
	check(rows.size()>=20 and game.career_hits.launches==1 and game.tire.global_position.is_finite(),"real observed physical route, one legal launch")
	check(not native_capture or captures.size()>=3,"three or more actual native active Skate frames")
	var result:Dictionary={"source":opts.source,"arm":opts.arm,"heading":opts.heading,"native":native_capture,"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"physics_hz":Engine.physics_ticks_per_second,"effective":SkateCameraRig.handheld_enabled(),"checks":checks,"failures":failures,"rows":rows,"captures":captures,"frame_safety":{"active_frames":safety_frames,"failures":safety_failures,"min_near_m":safety_min_near,"first_failures":safety_first_failures},"score":game.stage_score,"hit_ledger":game.career_hits.hits,"save_after":digest(),"settings_before":settings_digest,"settings_after":FileAccess.get_sha256("user://tirechaos-settings.cfg") if FileAccess.file_exists("user://tirechaos-settings.cfg") else "absent","state":game.state}
	var output:=FileAccess.open(str(opts.out).path_join("route.json"),FileAccess.WRITE)
	if output==null:quit(2);return
	output.store_string(JSON.stringify(result));output.close()
	print("SKATE_HANDHELD_ACTUAL_RESULT ",checks-failures,"/",checks," rows=",rows.size()," captures=",captures.size())
	game.trace.close()
	Engine.time_scale=1.0
	quit(0 if failures==0 else 1)
