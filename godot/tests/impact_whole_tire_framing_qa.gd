extends SceneTree
# Actual same heavy-crate hit and independent full-tire coverage regression.
# Explicit camera cadence stress and measured real handoff pose; no injected
# targets or contacts, no physics writes after the staged release.
const Runtime=preload("res://scripts/career_runtime.gd")
var g:Node3D
var checks:=0
var failures:=0
var before:=false
var capture_dir:=""
var camera_probe:=SphereShape3D.new()
var last_basis:=Basis.IDENTITY
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func _choose_crate()->Dictionary:
	var radius:=float(g.effective_spec().radius)
	for target in g.world.targets.get_children():
		if not target is DescentTarget or not is_instance_valid(target.moving_body) or target.kind!=0 or target.broken:continue
		var body:RigidBody3D=target.moving_body
		var site:=body.global_position
		if g.world.normal_at(site.x,site.z).y<.83:continue
		for heading_deg:float in [0.,15.,-15.,45.,-45.,90.,-90.,180.]:
			var h:=deg_to_rad(heading_deg)
			var direction:=Vector3(cos(h),0,sin(h))
			var p:=site-direction*(radius+2.4)
			p.y=CareerLaunchProfile.seated_y(g.world,p.x,p.z,g.effective_spec(),h)
			if g.world.normal_at(p.x,p.z).y<.83:continue
			var q:=PhysicsRayQueryParameters3D.create(p,site,3)
			var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty() and hit.collider==body:return {"target":target,"heading_deg":heading_deg,"distance":radius+2.4}
	return {}
# Independent denser sampling of the actual tire's oriented outer cylinder.
# Not using the production fit's rectangle or safety padding as the oracle.
func envelope_margin(cam:Camera3D,center:Vector3,basis:Basis,radius:float,width:float)->float:
	var viewport:=cam.get_viewport().get_visible_rect().size
	var margin:=1.
	var b:=basis.orthonormalized()
	for side:float in [-1.,1.]:
		for i in 64:
			var a:=TAU*float(i)/64.
			var p:=center+b.z*width*.5*side+(b.x*cos(a)+b.y*sin(a))*radius
			if -cam.to_local(p).z<=cam.near:return -1.
			var q:=cam.unproject_position(p)/viewport
			if not q.is_finite():return -1.
			margin=minf(margin,minf(minf(q.x,1.-q.x),minf(q.y,1.-q.y)))
	return margin

func sphere_clear(cam:Camera3D)->bool:
	camera_probe.radius=.16
	var q:=PhysicsShapeQueryParameters3D.new();q.shape=camera_probe;q.transform=Transform3D(Basis.IDENTITY,cam.global_position);q.collision_mask=15
	return cam.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()
func capture(label:String)->void:
	if capture_dir.is_empty():return
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	check(image.save_png(capture_dir.path_join(label+".png"))==OK,"actual native "+label)
	RenderingServer.render_loop_enabled=false
func run()->void:
	before="--expect-before-framing" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):capture_dir=a.trim_prefix("--capture-dir=")
	if DisplayServer.get_name()=="headless":capture_dir=""
	if not capture_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(capture_dir)
		RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(6)
	g.career.read_only=true
	for i in 6:
		g.career.progress.clean_stars[i]=3
		g.career.progress.clean_scores[i]=2000+i*500
	check(g._career_set_stage(0,Runtime.Progress.Mode.CAREER),"actual Irish stage selected read-only")
	g._select_tire(9);await ticks(6)
	check(g.career.selected_id=="heavy_truck" and absf(g.tire.mass-55.34)<.001,"actual same 55.34 kg heavy truck tyre")
	var chosen:=_choose_crate()
	check(not chosen.is_empty(),"existing authored moving crate and clear physical approach")
	if chosen.is_empty():quit(1);return
	var target:DescentTarget=chosen.target
	var body:CareerMovableProp=target.moving_body
	var id:String=target.target_id
	check(id=="B0-SITE-01","same actual photographed target")
	var h:=deg_to_rad(float(chosen.heading_deg))
	var forward:=Vector3(cos(h),0,sin(h))
	g.aim_slider.value=chosen.heading_deg;g.power_slider.value=11
	g.launch();await ticks(2)
	check(g.stage_score==0 and g.career_hits.hits.is_empty(),"score and target ledger untouched before staged approach")
	var spec:Dictionary=g.effective_spec()
	var radius:=float(spec.radius);var width:=float(spec.width)
	var start:=body.global_position-forward*float(chosen.distance)
	start.y=CareerLaunchProfile.seated_y(g.world,start.x,start.z,spec,h)
	g.tire.global_position=start;g.tire.rotation=Vector3(0,-h,0)
	var v:=forward.slide(g.world.normal_at(start.x,start.z)).normalized()*16.
	g.camera.manual=DescentCamera.Shot.DIRECTOR;g.camera.shot=DescentCamera.Shot.CHASE;g.camera.shot_age=3.;g.camera.initialized=false
	g.camera.update_camera(.016,start,v,true,g.world)
	g.tire.linear_velocity=v;g.tire.angular_velocity=g.tire.global_basis.z*(-CareerLaunchProfile.launch_spin(16.,radius))
	g.pre_contact_speed=16.;g.pre_contact_dir=v.normalized()
	for i in 500:
		await physics_frame
		if g.impact_cinematic.active or g.state!="RUNNING":break
	var seq:ImpactCinematic=g.impact_cinematic
	check(seq.active and seq.trigger_id==id and g.career_hits.hits.has(id) and target.broken and seq.bodies.size()==6,"same genuine solver contact, released panels, tracked ledger ID")
	if not seq.active or not target.broken:quit(1);return
	var cam:DescentCamera=g.camera
	var min_margin:=1.;var max_optical_change:=0.
	var handoff_clear:=true;var handoff_samples:=0
	var prior_angle:=0.0;var max_angle_step:=0.0;var have_angle:=false
	# Explicit camera cadence stress: real physics and released panels
	# continue running; presentation only is sampled in the documented
	# .5s clamped low-renderer cadence, no injected contact or body motion.
	g.set_process(false);seq.elapsed=0.
	for i in 7:
		await ticks(2)
		seq.step_clock(.5)
		var p:Vector3=g.tire.global_position
		last_basis=g.tire.global_basis
		if before:cam.call("update_impact_cinematic",seq,.5,p,g.tire.linear_velocity,g.world)
		else:cam.call("update_impact_cinematic",seq,.5,p,g.tire.linear_velocity,g.world,last_basis,width)
		var offset:=cam.global_position-p
		var angle:=atan2(offset.z,offset.x)
		if have_angle:max_angle_step=maxf(max_angle_step,absf(wrapf(angle-prior_angle,-PI,PI)))
		prior_angle=angle;have_angle=true
		if seq.elapsed>2.9 and not before:
			var transfer:Dictionary=seq.handoff_safety
			handoff_samples+=1
			handoff_clear=handoff_clear and sphere_clear(cam) and transfer.get("sphere_clear",false) and transfer.get("arc_clear",false) and float(transfer.get("horizontal_m",0.0))>=float(transfer.get("minimum_subject_radius_m",INF))
		var margin:=envelope_margin(cam,p,last_basis,radius,width)
		min_margin=minf(min_margin,margin)
		var optics:Dictionary=cam.get("impact_framing_last") if not before else {}
		if not before:
			max_optical_change=maxf(max_optical_change,float(optics.get("focal_before_mm",cam.lens.focal_mm))-float(optics.get("focal_after_mm",cam.lens.focal_mm)))
		Engine.time_scale=seq.time_factor()
		print("ACTUAL COARSE CAMERA FRAME ",JSON.stringify({"elapsed":seq.elapsed,"margin_uv":margin,"focal_mm":cam.lens.focal_mm,"position":LabTrace.vec(p),"camera":LabTrace.vec(cam.global_position),"envelope":optics,"handoff_safety":seq.handoff_safety,"actual_camera_sphere_clear":sphere_clear(cam)}))
		await capture("coarse-%02d"%i)
	if not before:
		check(min_margin>=.02,"whole actual rolling tire stays inside the seven low-renderer cadence frames")
		check(max_optical_change<=8.0,"no blanket wide-angle fallback during actual camera orbit")
		check(handoff_samples>0 and handoff_clear and max_angle_step<PI*.75,"actual polar handoff arc and camera sphere stay physically clear without an opposite-side snap")
	g.set_process(true)
	var continuous_clear:=true;var continuous_margin:=1.0;var continuous_angle_step:=0.0;var continuous_frames:=0
	for i in 240:
		await process_frame
		if not seq.active:break
		if not before:
			var p:Vector3=g.tire.global_position
			var offset:=cam.global_position-p
			var a:=atan2(offset.z,offset.x)
			continuous_angle_step=maxf(continuous_angle_step,absf(wrapf(a-prior_angle,-PI,PI)))
			prior_angle=a
			continuous_clear=continuous_clear and sphere_clear(cam)
			continuous_margin=minf(continuous_margin,envelope_margin(cam,p,g.tire.global_basis,radius,width))
			continuous_frames+=1
	if not before:
		check(continuous_frames>0 and continuous_clear and continuous_margin>=.02 and continuous_angle_step<deg_to_rad(12.0),"actual continuous final handoff remains whole-tire framed, sphere-safe and angularly smooth")
		print("ACTUAL CONTINUOUS HANDOFF ",JSON.stringify({"frames":continuous_frames,"min_margin_uv":continuous_margin,"max_angle_step_deg":rad_to_deg(continuous_angle_step),"sphere_clear":continuous_clear,"last_transfer":seq.handoff_safety}))
	# Completion changes the actual shot and restores time on this exact
	# frame; the resumed rig's first physical step is the following frame.
	var immediate_margin:=envelope_margin(cam,g.tire.global_position,g.tire.global_basis,radius,width)
	check(not seq.active and seq.elapsed==4. and cam.manual==DescentCamera.Shot.DIRECTOR and cam.shot==DescentCamera.Shot.SKATE and sphere_clear(cam) and immediate_margin>=.02 and is_equal_approx(Engine.time_scale,1.),"actual exact four-second sequence restores live default Skate shot with full tire and safe camera immediately")
	var follow:Dictionary=cam.skate.snapshot()
	var resume_frames:=0
	while not follow.get("active",false) and resume_frames<2:
		await process_frame
		resume_frames+=1;follow=cam.skate.snapshot()
	var resumed_margin:=envelope_margin(cam,g.tire.global_position,g.tire.global_basis,radius,width)
	check(cam.manual==DescentCamera.Shot.DIRECTOR and cam.shot==DescentCamera.Shot.SKATE and follow.get("active",false) and follow.get("framed",false) and follow.get("camera_sphere_clear",false) and sphere_clear(cam) and resumed_margin>=.02 and is_equal_approx(Engine.time_scale,1.),"actual active framed sphere-safe Skate rig steps within two display frames")
	print("ACTUAL SKATE RESUMPTION ",JSON.stringify({"resume_frames":resume_frames,"immediate_margin_uv":immediate_margin,"resumed_margin_uv":resumed_margin,"time_factor":Engine.time_scale,"shot":cam.shot,"skate":follow}))
	await capture("actual-skate-return")
	# Static camera-only regression of the actual 3.5s captured native pose
	# from artifact17922918269. The orientation comes from the same real
	# staged heavy-truck collision above. This is a projection fixture,
	# not a second physical hit or a claim of native video footage.
	var recorded_eye:=Vector3(97.226898,13.939224,-4.904667)
	var recorded_focus:=Vector3(100.844872,11.417211,-2.760470)
	var recorded_center:=Vector3(99.429283,11.502904,-3.133375)
	cam.global_position=recorded_eye;cam.look_at(recorded_focus)
	cam.lens.focal_mm=44.246468;cam.lens._apply();cam.fov=cam.lens.fov_degrees()
	var baseline_margin:=envelope_margin(cam,recorded_center,last_basis,radius,width)
	check(baseline_margin<0.,"captured handoff pose genuinely crops actual tire envelope before repair")
	if not before:
		var original_ev:=cam.lens.ev100_equivalent()
		var helper:Script=load("res://scripts/impact_framing.gd")
		var result:Dictionary=helper.call("fit",cam,recorded_focus,recorded_center,last_basis,radius,width,cam.lens)
		var repaired_margin:=envelope_margin(cam,recorded_center,last_basis,radius,width)
		check(repaired_margin>=.03 and result.whole_tire_clear,"actual captured crop repaired with entire oriented envelope inside viewport")
		check(cam.global_position.distance_to(recorded_eye)<.001 and absf(cam.lens.ev100_equivalent()-original_ev)<.001,"framing repair changes neither physical camera position nor exposure")
		check(absf(cam.lens.focal_mm-44.246468)<.001,"observed handoff repair preserves 44.25mm optical composition, minimal safe pan only")
		print("CAPTURED HANDOFF REGRESSION ",JSON.stringify({"before_margin_uv":baseline_margin,"after_margin_uv":repaired_margin,"focal_mm":cam.lens.focal_mm,"aim_correction_m":result.aim_correction_m,"actual_body_basis":str(last_basis)}))
	else:print("CAPTURED HANDOFF BASELINE margin_uv=",baseline_margin)
	print("WHOLE TIRE CAMERA QA ",checks-failures,"/",checks," failures=",failures," coarse_min_margin=",min_margin," max_focal_change_mm=",max_optical_change)
	quit(1 if failures>0 else 0)
