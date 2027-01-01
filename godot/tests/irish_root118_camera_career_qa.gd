extends SceneTree
## Actual combined fixed-space/real camera owner and READY same-rig proof.
## No tire pose, velocity, score, target or camera pose injection.
class RenderAudit:
	extends Node
	var collect:Callable
	func _process(_dt:float)->void:
		if collect.is_valid():collect.call()
const FullSourcePolicy=preload("res://tests/irish_root118_camera_full_source_policy.gd")
var game:Node3D
var checks:=0
var failures:=0
var sphere:=SphereShape3D.new()
var render_audit:Array[Dictionary]=[]
var native_receipts:Array[Dictionary]=[]
var native_keys:Dictionary={}
var native_dir:=""
var render_probe:RenderAudit
var original_rig_id:=0
var owner_start:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func tf(t:Transform3D)->Array:return [v(t.basis.x),v(t.basis.y),v(t.basis.z),v(t.origin)]
func digest()->String:return FileAccess.get_sha256("user://descent_career_v2.cfg") if FileAccess.file_exists("user://descent_career_v2.cfg") else "absent"
func earned_save_snapshot()->Dictionary:
	var path:="user://descent_career_v2.cfg"
	if not FileAccess.file_exists(path):return {"present":false,"valid":game.state!="RESULTS"}
	var cfg:=ConfigFile.new()
	if cfg.load(path)!=OK:return {"present":true,"valid":false,"reason":"actual save unreadable"}
	var records:Dictionary=cfg.get_value("career","records",{})
	var key0:String="clean:"+CareerProgress.STAGE_IDS[0]+":child_bike"
	var rec:Dictionary=records.get(key0,{})
	var stars:Array=cfg.get_value("career","clean_stars",[])
	var scores:Array=cfg.get_value("career","clean_scores",[])
	var run_stars:int=game.run_stars
	var expected_score:int=game.stage_score if run_stars>0 else 0
	var valid:bool=game.state=="RESULTS" and records.size()==1 and int(rec.get("plays",-1))==1 and int(rec.get("best_hits",-1))==game.career_hits.hits.size() and int(rec.get("clears",-1))==(1 if run_stars>0 else 0) and int(rec.get("best_score",-1))==expected_score and int(rec.get("best_stars",-1))==run_stars
	valid=valid and stars.size()==6 and scores.size()==6 and int(stars[0])==run_stars and int(scores[0])==expected_score and int(cfg.get_value("legacy","furthest_stage",-1))==0 and int(cfg.get_value("legacy","best_score",-1))==0
	return {"present":true,"valid":valid,"record_key":key0,"actual_record":rec,"actual_clean_stars":stars,"actual_clean_scores":scores,"actual_run_stars":run_stars,"actual_earned_tires":game.career.progress.available_tires(),"actual_selected_tire":cfg.get_value("career","selected_tire",""),"actual_attempt_serial":cfg.get_value("career","attempt_serial",-1),"actual_ledger_count":game.career_hits.hits.size()}
func key(code:Key)->void:
	var e:=InputEventKey.new();e.pressed=true;e.keycode=code;game._unhandled_input(e)
func surface(p:Vector3)->float:return CameraSubjectVisibility.surface(game.world,p)
func current_proxy_count()->int:return game.find_children("ActualFixedCameraRenderView","Camera3D",true,false).size()
func is_actual_handheld()->bool:
	var rig:SkateCameraRig=game.camera.skate
	return rig.active and (game.camera.shot==DescentCamera.Shot.SKATE or (game.state=="READY" and rig.ready_primed))
func viewport_rect(panel:Control)->Rect2:
	var m:=panel.get_global_transform_with_canvas()
	var a:=m*Vector2.ZERO;var b:=m*Vector2(panel.size.x,0)
	var c:=m*Vector2(0,panel.size.y);var d:=m*panel.size
	var lo:=a.min(b).min(c).min(d);var hi:=a.max(b).max(c).max(d)
	return Rect2(lo,hi-lo)
func actual_geometry(cam:Camera3D)->Dictionary:
	# Same actual source collision sphere and 64 collision-cylinder boundary
	# points as independent Skate READY fixture. Never infer from rig labels.
	var p:Vector3=game.tire.global_position
	var eye:=cam.global_position
	var size:=cam.get_viewport().get_visible_rect().size
	var radius:float=game.camera.subject_radius
	var row:Dictionary={"actual_view_size":[size.x,size.y],"actual_eye_m":eye.y-surface(eye),"actual_fov":cam.fov,"actual_handheld":is_actual_handheld()}
	if not row.actual_handheld:return row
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
	var ground_rays:Array[Dictionary]=[]
	for x:float in [.28,.5,.72]:
		for y:float in [.70,.87]:
			var point:=Vector2(size.x*x,size.y*y)
			var origin:=cam.project_ray_origin(point)
			var ray_dir:=cam.project_ray_normal(point)
			var ray:=PhysicsRayQueryParameters3D.create(origin,origin+ray_dir*80.0,1)
			ray.hit_back_faces=true
			var hit:Dictionary=space.intersect_ray(ray)
			# Original strict ground classification unmodified. Preserve actual
			# ray geometry including rejected blockers and truly absent hits.
			var classified:bool=not hit.is_empty() and (FreeExplorePlacement.is_ground(game.world,hit.get("collider")) or absf(float(hit.position.y)-surface(hit.position))<.38)
			if classified:ground_hits+=1
			var actual:Dictionary={"uv":[x,y],"origin":v(origin),"direction":v(ray_dir),"max_distance_m":80.,"hit":not hit.is_empty(),"classified_ground":classified}
			if not hit.is_empty():
				var collider:Object=hit.get("collider")
				var hp:Vector3=hit.position
				var normal:Vector3=hit.normal
				actual["collider_name"]=str(collider.name) if collider is Node else ""
				actual["collider_class"]=collider.get_class() if is_instance_valid(collider) else ""
				actual["collider_layer"]=collider.collision_layer if collider is CollisionObject3D else -1
				actual["collider_shape_index"]=hit.get("shape",-1)
				actual["actual_hit_position"]=v(hp)
				actual["actual_hit_normal"]=v(normal)
				actual["actual_hit_distance_m"]=origin.distance_to(hp)
				actual["actual_source_ground_y"]=surface(hp)
				actual["actual_source_ground_error_m"]=absf(hp.y-surface(hp))
			ground_rays.append(actual)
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
	var cylinder_shape:CollisionShape3D
	for child in game.tire.get_children():
		if child is CollisionShape3D and child.shape is CylinderShape3D:cylinder_shape=child;break
	var cylinder_whole:=false
	var cylinder_height:=0.
	if is_instance_valid(cylinder_shape):
		var cylinder:=cylinder_shape.shape as CylinderShape3D
		row["physical_cylinder_radius_m"]=cylinder.radius
		row["physical_cylinder_width_m"]=cylinder.height
		row["physical_cylinder_axis"]=v(cylinder_shape.global_basis.y.normalized())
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
		var subject_rect:=Rect2(cmin*size,(cmax-cmin)*size)
		var panel:Control=game.launch_controls
		var visible_panel:=is_instance_valid(panel) and panel.is_visible_in_tree()
		var hud_rect:=viewport_rect(panel) if visible_panel else Rect2()
		row["actual_launch_panel_visible"]=visible_panel
		row["actual_launch_panel_rect"]=[hud_rect.position.x,hud_rect.position.y,hud_rect.size.x,hud_rect.size.y]
		row["actual_launch_panel_in_viewport"]=visible_panel and Rect2(Vector2.ZERO,size).encloses(hud_rect)
		row["actual_launch_panel_overlap_fraction"]=subject_rect.intersection(hud_rect).get_area()/maxf(1e-6,subject_rect.get_area()) if visible_panel else 0.
	row["physical_cylinder_framed"]=cylinder_whole
	row["physical_cylinder_height_fraction"]=cylinder_height
	row["sphere_clear"]=space.intersect_shape(q,1).is_empty()
	row["near_min_clearance_m"]=near_clearance
	row["ground_ray_hits"]=ground_hits
	row["ground_ray_total"]=6
	row["actual_ground_ray_receipts"]=ground_rays
	row["center_uv"]=[center.x/size.x,center.y/size.y]
	row["framed"]=cam.is_position_in_frustum(p) and not cam.is_position_behind(p)
	row["sphere_envelope_framed"]=whole
	row["bbox_uv"]=[min_uv.x,min_uv.y,max_uv.x,max_uv.y]
	row["los_clear"]=space.intersect_ray(los).is_empty()
	row["actual_camera_tire_offset"]=v(eye-p)
	return row
func owner_sample(step:int,start_active:int,start_skips:int)->Dictionary:
	var owner:DescentCamera=game.camera
	var presenter:FixedCameraPresentation=game.fixed_camera_presentation
	var gate:FixedSpaceCinematicGate=game.fixed_space_cinematic_gate
	var rig:Dictionary=owner.skate.snapshot()
	return {"step":step,"position":v(game.tire.global_position),"orientation":tf(game.tire.global_transform),"velocity":v(game.tire.linear_velocity),"angular":v(game.tire.angular_velocity),"sleeping":game.tire.sleeping,"state":game.state,"game_s":game.time,
		"score":game.stage_score,"hits":game.career_hits.hits.size(),"scale":Engine.time_scale,"active_step":gate.active_step-start_active,"skips":gate.skipped_steps-start_skips,
		"actual_aim_deg":rad_to_deg(game.aim),"actual_tire_frozen":game.tire.freeze,"actual_owner_transform":tf(owner.global_transform),"actual_owner_lens":owner.lens_snapshot(),"actual_owner_director":owner.director_snapshot(),
		"actual_owner_shot":owner.shot,"actual_manual":owner.manual,"actual_ready_primed":owner.skate.ready_primed,"actual_owner_rig_same":owner.skate.get_instance_id()==original_rig_id,
		"actual_absolute_rig_tick":presenter.tick_count,"actual_relative_rig_tick":presenter.tick_count-owner_start,"actual_pose_epoch":presenter.pose_epoch,
		"actual_proxy_count":current_proxy_count(),"actual_owner_current":owner.current,"actual_proxy_current":is_instance_valid(presenter.proxy) and presenter.proxy.current,
		"actual_standoff_m":owner.skate.handheld_ordinary_range_m,"actual_emergency_cuts":rig.get("emergency_cuts",0),"geometry":actual_geometry(owner)}
func collect_render()->void:
	if not is_instance_valid(game) or not is_instance_valid(game.tire):return
	var presenter:FixedCameraPresentation=game.fixed_camera_presentation
	if not is_instance_valid(presenter.proxy):return
	var cam:Camera3D=presenter.proxy
	render_audit.append({"actual_process_frame":Engine.get_process_frames(),"actual_physics_frame":Engine.get_physics_frames(),"actual_pose_epoch":presenter.pose_epoch,"actual_rig_tick":presenter.tick_count,"actual_proxy_count":current_proxy_count(),"actual_proxy_current":cam.current,"actual_owner_current":game.camera.current,"state":game.state,"actual_render_transform":tf(cam.global_transform),"actual_geometry":actual_geometry(cam)})
func native_capture()->void:
	if native_dir.is_empty() or not is_instance_valid(game) or not is_instance_valid(game.tire) or not is_instance_valid(game.fixed_camera_presentation.proxy):return
	var key0:=""
	if game.state=="READY":key0="actual_ready"
	elif game.state=="RUNNING" and game.time<.12:key0="actual_release"
	elif game.impact_cinematic.active and game.impact_cinematic.elapsed>=.35 and game.impact_cinematic.elapsed<.75:key0="actual_impact_close"
	elif game.state=="RUNNING" and game.first_career_contact_used and not game.impact_cinematic.active:key0="actual_return"
	if key0.is_empty() or native_keys.has(key0):return
	var image:Image=root.get_texture().get_image()
	if image==null or image.is_empty():return
	var path:=native_dir+"/"+key0+".png"
	if image.save_png(path)!=OK:return
	native_keys[key0]=true
	var cam:Camera3D=game.fixed_camera_presentation.proxy
	native_receipts.append({"key":key0,"file":path,"actual_process_frame":Engine.get_process_frames(),"actual_physics_frame":Engine.get_physics_frames(),"actual_render_pose":tf(cam.global_transform),"actual_owner_pose":tf(game.camera.global_transform),"actual_width":image.get_width(),"actual_height":image.get_height(),"actual_geometry":actual_geometry(cam)})
func safe(g:Dictionary,ready:bool)->bool:
	if not bool(g.get("actual_handheld",false)):return true
	var ok:bool=bool(g.get("sphere_clear",false)) and bool(g.get("sphere_envelope_framed",false)) and bool(g.get("physical_cylinder_framed",false)) and bool(g.get("los_clear",false)) and float(g.get("near_min_clearance_m",0))>=.05 and int(g.get("ground_ray_hits",0))>=1
	if ready:ok=ok and bool(g.get("actual_launch_panel_visible",false)) and bool(g.get("actual_launch_panel_in_viewport",false)) and float(g.get("actual_launch_panel_overlap_fraction",1.))<.001
	return ok
func visible_click(point:Vector2)->void:
	var m:=InputEventMouseMotion.new();m.position=point;m.global_position=point;root.push_input(m,true);await process_frame
	for pressed:bool in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=point;e.global_position=point;e.pressed=pressed;root.push_input(e,true)
		await process_frame

func current_aim_pointer(slider:HSlider,value:float)->bool:
	var inst:=game.get("career_launch_instrument") as CareerLaunchInstrument
	if not is_instance_valid(inst):return false
	for i in 12:
		if inst.is_visible_in_tree() and inst.angle.available():break
		await process_frame
	print("ACTUAL_AIM_INSTRUMENT visible=",inst.is_visible_in_tree()," available=",inst.angle.available()," source=",inst.angle.source==slider," root=",root.get_visible_rect()," rect=",inst.angle.get_global_rect())
	if not inst.is_visible_in_tree() or not inst.angle.available() or inst.angle.source!=slider:return false
	var box:=inst.angle.get_global_rect()
	if not root.get_visible_rect().encloses(box):return false
	var a:=deg_to_rad(value)
	await visible_click(box.get_center()+Vector2(sin(a),-cos(a))*minf(box.size.x,box.size.y)*.33)
	print("ACTUAL_AIM_POINTER expected=",value," selected=",slider.value," actual=",rad_to_deg(game.aim)," focus=",root.gui_get_focus_owner()==inst.angle)
	return absf(wrapf(slider.value-value,-180.,180.))<=.11 and root.gui_get_focus_owner()==inst.angle

func current_power_pointer(slider:HSlider,value:float)->bool:
	var inst:=game.get("career_launch_instrument") as CareerLaunchInstrument
	if not is_instance_valid(inst):return false
	for i in 12:
		if inst.is_visible_in_tree() and inst.power.available():break
		await process_frame
	print("ACTUAL_POWER_INSTRUMENT visible=",inst.is_visible_in_tree()," available=",inst.power.available()," source=",inst.power.source==slider," root=",root.get_visible_rect()," rect=",inst.power.get_global_rect())
	if not inst.is_visible_in_tree() or not inst.power.available() or inst.power.source!=slider:return false
	var box:=inst.power.get_global_rect()
	if not root.get_visible_rect().encloses(box):return false
	await visible_click(box.position+Vector2(7.+(value-slider.min_value)/(slider.max_value-slider.min_value)*(box.size.x-14.),box.size.y*.5))
	print("ACTUAL_POWER_POINTER expected=",value," selected=",slider.value," actual=",game.speed," focus=",root.gui_get_focus_owner()==inst.power)
	return absf(slider.value-value)<.11 and root.gui_get_focus_owner()==inst.power

func run()->void:
	var arm:="positive";var mode:="auto";var heading:=0;var fps:=120
	var intimate_arm:="";var source_sha:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--combined-ready-arm="):arm=arg.trim_prefix("--combined-ready-arm=")
		if arg.begins_with("--combined-case="):mode=arg.trim_prefix("--combined-case=")
		if arg.begins_with("--combined-heading="):heading=arg.trim_prefix("--combined-heading=").to_int()
		if arg.begins_with("--combined-fps="):fps=arg.trim_prefix("--combined-fps=").to_int()
		if arg.begins_with("--combined-native-dir="):native_dir=arg.trim_prefix("--combined-native-dir=")
		if arg.begins_with("--intimate-arm="):intimate_arm=arg.trim_prefix("--intimate-arm=")
		if arg.begins_with("--intimate-source-sha="):source_sha=arg.trim_prefix("--intimate-source-sha=")
	var expected:=arm=="positive"
	check(ExperimentalFeatures.runtime_requested(&"skate_swept_sidestep_review") and ExperimentalFeatures.runtime_requested(&"skate_reachable_return_review") and ExperimentalFeatures.cli_decision(&"skate_reachable_return_review")==true,"actual reachable return enabled for every swept sidestep comparison arm")
	check(ExperimentalFeatures.runtime_requested(&"skate_airborne_frame_review") and ExperimentalFeatures.cli_decision(&"skate_airborne_frame_review")==true,"actual vertical framing enabled for every reachable comparison arm")
	check(ExperimentalFeatures.runtime_requested(&"skate_all_impact_return_review") and ExperimentalFeatures.cli_decision(&"skate_all_impact_return_review")==true,"actual all-auto return enabled for every vertical comparison arm")
	var intimate_expected:=true
	var required:Variant=true if intimate_arm=="positive" else false if intimate_arm=="negative" else null
	check(ExperimentalFeatures.cli_decision(&"skate_minimum_oversize_fit_review")==required and ExperimentalFeatures.cli_decision(&"skate_short_hero_return_review")==required and ExperimentalFeatures.runtime_requested(&"skate_minimum_oversize_fit_review")== (intimate_arm=="positive") and ExperimentalFeatures.runtime_requested(&"skate_short_hero_return_review")== (intimate_arm=="positive"),"actual integrated optional camera arm")
	check(arm=="positive" and mode=="auto" and (heading in [0,25] and fps==120 and intimate_arm in ["positive","negative","stock"]) and source_sha.length()==40,"fixed ordinary READY positive, independent intimate mount arm and exact source receipt")
	check(ExperimentalFeatures.runtime_requested(&"skate_intimate_mount_review")==intimate_expected and ExperimentalFeatures.cli_decision(&"skate_intimate_mount_review")==true,"same qualified intimate camera across every new option arm")
	check(arm in ["stock","positive","negative"] and mode in ["auto","manual_before","retry"] and heading in [-25,0,25] and fps in [30,60,120],"predeclared independent camera context")
	check(OS.get_environment("IRISH_COMBINED_CAMERA_ISOLATED")=="1" and "irish-combined-camera-qa" in OS.get_environment("XDG_DATA_HOME") and digest()=="absent" and not FileAccess.file_exists("user://tirechaos-settings.cfg"),"actual fresh disposable profile")
	if failures>0:quit(2);return
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	render_probe=RenderAudit.new();render_probe.collect=collect_render;render_probe.process_priority=10000;root.add_child(render_probe)
	if not native_dir.is_empty():
		check(DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus" and DirAccess.make_dir_recursive_absolute(native_dir)==OK,"actual native Forward+ capture path")
		RenderingServer.frame_post_draw.connect(native_capture)
	for i in 12:await physics_frame
	if not is_instance_valid(game.tire) or not is_instance_valid(game.world):check(false,"actual fresh tire/world");quit(2);return
	check(game.state=="READY" and game.biome==0 and game.next_gen_career and game.career.mode==0 and game.career.selected_id=="child_bike" and game.tire.freeze,"actual ordinary child Ireland READY")
	var full_receipt:=FullSourcePolicy.receipt(game,arm)
	for name in full_receipt.checks:check(bool(full_receipt.checks[name]),"actual integrated source "+str(name))
	if not bool(full_receipt.valid):
		print("IRISH_COMBINED_FULL_SOURCE_RED "+JSON.stringify(full_receipt));game.trace.close();quit(2);return
	check(not ExperimentalFeatures.runtime_requested(&"impact_physics_clock_review") and ExperimentalFeatures.runtime_requested(&"impact_fixed_space_gate_review") and ExperimentalFeatures.runtime_requested(&"irish_fixed_camera_presentation_review") and ExperimentalFeatures.runtime_requested(&"skate_handheld_review") and ExperimentalFeatures.runtime_requested(&"skate_standoff_review") and ExperimentalFeatures.runtime_requested(&"skate_ready_operator_review")==expected and ExperimentalFeatures.cli_decision(&"skate_ready_operator_review")==(null if arm=="stock" else expected),"actual requested fixed camera/space and independent READY policy")
	check(game._fixed_space_cinematic_gate_enabled() and game._fixed_camera_presentation_enabled() and current_proxy_count()==1 and game.fixed_camera_presentation.proxy.current and not game.camera.current and is_instance_valid(game.fixed_camera_presentation.proxy_exposure) and game.fixed_camera_presentation.proxy_exposure!=game.world.exposure,"actual one current independent physical render camera")
	check(game.launch_button.visible and not game.launch_button.disabled and is_equal_approx(game.speed,12.) and is_zero_approx(game.aim),"untouched actual launch controls")
	if failures>0:quit(2);return
	original_rig_id=game.camera.skate.get_instance_id()
	var ready_start:Vector3=game.tire.global_position
	var ready_active:int=game.fixed_space_cinematic_gate.active_step;var ready_skips:int=game.fixed_space_cinematic_gate.skipped_steps
	owner_start=game.fixed_camera_presentation.tick_count
	var ready_rows:Array[Dictionary]=[owner_sample(0,ready_active,ready_skips)]
	if heading!=0:check(await current_aim_pointer(game.aim_slider,float(heading)),"actual current visible compass pointer")
	check(is_equal_approx(rad_to_deg(game.aim),float(heading)),"actual user aim selection")
	for i in range(1,121):
		await physics_frame
		ready_rows.append(owner_sample(i,ready_active,ready_skips))
	check(game.tire.global_position==ready_start and game.tire.linear_velocity==Vector3.ZERO and game.tire.freeze and game.stage_score==0 and game.career_hits.launches==0,"actual aim changes camera only, frozen tire and score untouched")
	if expected:
		check(ready_rows.all(func(r):return bool(r.actual_ready_primed) and bool(r.actual_owner_rig_same) and r.actual_proxy_count==1 and bool(r.actual_proxy_current) and not bool(r.actual_owner_current) and int(r.actual_emergency_cuts)==0 and safe(r.geometry,true)),"actual all READY owner cylinder/sphere/ground/LOS/HUD safe, same rig and one proxy")
		var settled:Dictionary=ready_rows[-1]
		check(float(settled.geometry.actual_eye_m)>=.55 and float(settled.geometry.actual_eye_m)<=.85 and is_equal_approx(float(settled.actual_standoff_m),1.85 if intimate_expected else 2.35) and String(settled.actual_owner_lens.profile)=="SKATE_READY" and is_equal_approx(float(settled.actual_owner_lens.focal_mm),18.),"actual settled same physical READY eye/standoff/18mm lens")
		check(float(ready_rows[0].geometry.physical_cylinder_height_fraction)>=.78*float(settled.geometry.physical_cylinder_height_fraction),"actual initial READY cylinder scale relative to settled")
		if heading!=0:
			var initial_az:float=ready_rows[0].actual_owner_director.skate.ready_actual_azimuth_deg
			var actual_az:float=settled.actual_owner_director.skate.ready_actual_azimuth_deg
			var target_az:float=settled.actual_owner_director.skate.ready_target_azimuth_deg
			check(absf(wrapf(actual_az-initial_az,-180.,180.))>=absf(float(heading))*.35 and absf(wrapf(actual_az-target_az,-180.,180.))<=16.,"actual visible camera follows user aim after bounded READY easing, tire unchanged")
	else:check(not game.camera.skate.ready_primed,"stock and explicit negative old READY rig unchanged")
	if mode=="manual_before":
		key(KEY_C)
		for i in 12:await physics_frame
		check(game.camera.manual!=0 and not game.camera.skate.ready_primed and current_proxy_count()==1,"actual manual camera controls retained through fixed owner")
	var prior_eye:Vector3=game.camera.global_position
	var prior:=owner_sample(0,ready_active,ready_skips)
	var start:Vector3=game.tire.global_position
	key(KEY_SPACE)
	check(game.state=="RUNNING" and is_equal_approx(game.tire.linear_velocity.length(),12.) and game.career_hits.launches==1,"one actual legal SPACE release")
	var start_tick:=Engine.get_physics_frames();var start_process:=Engine.get_process_frames()
	var active_start:int=game.fixed_space_cinematic_gate.active_step;var skip_start:int=game.fixed_space_cinematic_gate.skipped_steps
	owner_start=game.fixed_camera_presentation.tick_count
	var rows:Array[Dictionary]=[owner_sample(0,active_start,skip_start)]
	for i in range(1,1201):
		await physics_frame
		rows.append(owner_sample(i,active_start,skip_start))
		if game.state!="RUNNING":break
	var actual_steps:int=int(rows[-1].step)
	var earned:=earned_save_snapshot()
	check(actual_steps>0 and (actual_steps==1200 or (game.state=="RESULTS" and bool(earned.valid))) and rows.size()==actual_steps+1 and rows[-1].actual_relative_rig_tick==actual_steps and rows[-1].active_step+rows[-1].skips==actual_steps,"actual complete observed unscaled rig ticks, permitted/withheld solver, legitimate terminal if early")
	check(bool(earned.valid),"actual absent running save or genuinely earned terminal career record")
	check(rows.all(func(r):return r.actual_owner_rig_same and r.actual_proxy_count==1 and r.actual_proxy_current and not r.actual_owner_current and r.scale==1.),"actual one proxy, same rig, fixed engine scale across actual run")
	if expected and mode!="manual_before":
		var r:Dictionary=rows[1]
		var first_eye:=Vector3(r.actual_owner_transform[3][0],r.actual_owner_transform[3][1],r.actual_owner_transform[3][2])
		var first_speed:=Vector3(r.velocity[0],r.velocity[1],r.velocity[2]).length()
		check(r.actual_owner_shot==DescentCamera.Shot.SKATE and not bool(r.actual_ready_primed) and bool(r.actual_owner_rig_same) and first_eye.distance_to(prior_eye)<=(first_speed+8.)/120.+.16 and safe(r.geometry,false),"actual first release same existing grounded rig, bounded physical camera step")
		check(float(r.geometry.physical_cylinder_height_fraction)>=.78*float(prior.geometry.physical_cylinder_height_fraction) and absf(float(r.actual_owner_lens.focal_mm)-18.)<=1.,"actual first release retains physical cylinder projection and lens")
		check(rows.all(func(q):return not bool(q.geometry.actual_handheld) or (int(q.actual_emergency_cuts)==0 and safe(q.geometry,false))),"all actual canonical handheld run samples satisfy source physical safety")
	var final:Dictionary={"score":game.stage_score,"ledger":game.career_hits.hits.duplicate(true),"state":game.state,"save_after":digest(),"actual_earned_save":earned,"actual_observed_steps":actual_steps}
	var retry_receipt:Dictionary={}
	if mode=="retry":
		var epoch:int=game.fixed_camera_presentation.pose_epoch
		key(KEY_R)
		retry_receipt={"actual_immediate_ready":game.state=="READY","actual_one_proxy":current_proxy_count()==1,"actual_proxy_matches_initialized_rig":game.fixed_camera_presentation.proxy.global_transform==game.camera.global_transform,"actual_epoch_advanced":game.fixed_camera_presentation.pose_epoch==epoch+1,"actual_same_rig":game.camera.skate.get_instance_id()==original_rig_id,"actual_geometry":actual_geometry(game.fixed_camera_presentation.proxy)}
		check(retry_receipt.actual_immediate_ready and retry_receipt.actual_one_proxy and retry_receipt.actual_proxy_matches_initialized_rig and retry_receipt.actual_epoch_advanced and retry_receipt.actual_same_rig and game.stage_score==0 and game.tire.freeze,"actual retry first READY view is current new initialized rig, not stale previous run")
		var retry_epoch:int=game.fixed_camera_presentation.pose_epoch
		for i in 2:await process_frame
		var first_render:Dictionary={}
		for r in render_audit:
			if int(r.actual_pose_epoch)==retry_epoch and r.state=="READY":first_render=r;break
		retry_receipt["actual_first_processed_ready_render"]=first_render
		check(not first_render.is_empty() and first_render.actual_proxy_count==1 and first_render.actual_proxy_current and safe(first_render.actual_geometry,true),"actual first processed retry READY render is new pose epoch and safe")
	check(not FileAccess.file_exists("user://tirechaos-settings.cfg"),"no unrelated settings save")
	render_probe.set_process(false)
	check(not render_audit.is_empty() and render_audit.all(func(r):return r.actual_proxy_count==1 and r.actual_proxy_current and not r.actual_owner_current and safe(r.actual_geometry,r.state=="READY")),"actual render-only current view geometry/HUD safe at observed process frames")
	if not native_dir.is_empty():
		if RenderingServer.frame_post_draw.is_connected(native_capture):RenderingServer.frame_post_draw.disconnect(native_capture)
		check(native_keys.has("actual_ready") and native_keys.has("actual_release") and native_keys.has("actual_impact_close") and native_keys.has("actual_return"),"actual native pixels for READY, release, impact and return")
	# Raw render audit is deliberately separate field from authoritative
	# camera/physical per-engine-tick rows; no equality claim across FPS.
	print("IRISH_COMBINED_CAMERA_ROUTE "+JSON.stringify({"arm":arm,"actual_combined_intimate_arm":intimate_arm,"actual_intimate_mount_effective":intimate_expected,"source_sha":source_sha,"actual_integrated_new_camera_arm":intimate_arm,"case":mode,"heading":heading,"fps":fps,"actual_full_source":full_receipt,"checks":checks,"failures":failures,"actual_ready_rows":ready_rows,"actual_rows":rows,"actual_render_audit":render_audit,"actual_native_receipts":native_receipts,"actual_retry":retry_receipt,"start_position":v(start),"actual_physics_ticks":Engine.get_physics_frames()-start_tick,"actual_process_frames":Engine.get_process_frames()-start_process,"final":final,"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name()}))
	# All legitimate render/game/tick/score/terminal-save receipts above are
	# complete. SceneTree.physics_frame precedes Node._physics_process: quit
	# alone may still permit one late camera callback in this same frame.
	# Disable scene ownership only after the final measured receipt, then
	# close the original sidecars exactly once; never rewrite or normalize.
	game.set_process(false);game.set_physics_process(false)
	game.process_mode=Node.PROCESS_MODE_DISABLED
	game.fixed_camera_presentation.close(game.camera);game.trace.close();Engine.time_scale=1.
	quit(0 if failures==0 else 1)
