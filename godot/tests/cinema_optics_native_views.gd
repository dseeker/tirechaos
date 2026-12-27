extends SceneTree
# Real game capture, not a marketing mock-up. Native frames compare only
# scene optics off/on at an identical paused physical pose, actual HUD on.
# "staged-crate" uses an eligible real crate approach; explicitly labelled
# staged, with unmodified target/collision/score and normal director after release.
const Runtime=preload("res://scripts/career_runtime.gd")
var g:Node3D
var output:=""
var source:=""
var mode:="natural"
var rows:Array[Dictionary]=[]
var failures:=0
var compatibility:=false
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
func state()->Dictionary:
	var tire:RigidBody3D=g.tire
	var camera:DescentCamera=g.camera
	var parts:Array=[]
	for body in g.world.debris.get_children():
		if body is RigidBody3D:parts.append({"p":LabTrace.vec(body.global_position),"v":LabTrace.vec(body.linear_velocity),"mass":body.mass,"framed":camera.is_position_in_frustum(body.global_position)})
	var bursts:Array=[]
	for burst in get_nodes_in_group(ImpactSpectacle.GROUP):
		if not burst is ImpactSpectacle or burst.get_child_count()<2:continue
		var dust:CPUParticles3D=burst.get_child(0)
		var chips:CPUParticles3D=burst.get_child(1)
		bursts.append({"dust":dust.amount,"chips":chips.amount,"age":burst.age})
	return {"tire":LabTrace.vec(tire.global_position),"velocity":LabTrace.vec(tire.linear_velocity),"spin":LabTrace.vec(tire.angular_velocity),"score":g.stage_score,"hits":g.career_hits.hits.keys(),"time":g.time,"distance":g.distance,"camera":LabTrace.vec(camera.global_position),"camera_direction":LabTrace.vec(-camera.global_basis.z),"lens":camera.lens_snapshot(),"shot":camera.shot,"tire_framed":camera.is_position_in_frustum(tire.global_position),"parts":parts,"bursts":bursts,"orbit_active":g.impact_cinematic.active,"orbit_elapsed":g.impact_cinematic.elapsed,"shots":g.shots}

func capture(label:String,diagnostic:bool=false)->void:
	var old_pause:=paused
	paused=true
	var physical_before:=state()
	var fx:CinematicLensFX=g.lens_fx
	var old_allowed:=fx.allowed
	fx.allowed=true
	fx.clear()
	RenderingServer.render_loop_enabled=true
	await drawn()
	var before_img:=root.get_texture().get_image()
	var before_path:=output.path_join(label+"-before.png")
	var baseline_ok:=before_img!=null and not before_img.is_empty() and before_img.save_png(before_path)==OK
	check(baseline_ok,label+" actual baseline framebuffer")
	if not baseline_ok:
		fx.allowed=old_allowed;paused=old_pause;return
	var profile:String=g.camera.lens.profile
	if diagnostic:profile="SOURCE_SUN_DIAGNOSTIC_WIDE"
	# Explicit high optics tier at this same frozen pose, or reduced native
	# Compatibility tier. Normal settings are restored after the pair.
	fx.refresh(.12,profile,true,1.0,g.camera,g.world,2,compatibility)
	fx.probe_sun()
	for i in 12:fx.refresh(.12,profile,true,1.0,g.camera,g.world,2,compatibility)
	var optics:=fx.snapshot()
	await drawn()
	var after_img:=root.get_texture().get_image()
	var after_path:=output.path_join(label+"-after.png")
	var candidate_ok:=after_img!=null and not after_img.is_empty() and after_img.get_size()==before_img.get_size() and after_img.save_png(after_path)==OK
	check(candidate_ok,label+" actual candidate framebuffer")
	if not candidate_ok:
		fx.clear();fx.allowed=old_allowed;paused=old_pause;return
	var physical_after:=state()
	# Exact world/body/camera/score/physical lens equality between captures.
	check(physical_after==physical_before,label+" paired physics, scoring, camera pose and physical lens unchanged")
	check(optics.visible and absf(float(optics.distortion))>.0001 and float(optics.fringe)>.0001,label+" actual renderer pass visible")
	check(not compatibility or (optics.reduced_backend and optics.dirt==0.0),label+" GL fallback has no lens dirt")
	var row:={"name":label,"diagnostic_non_gameplay":diagnostic,"physical":physical_before,"optics":optics,"width":before_img.get_width(),"height":before_img.get_height(),"before_sha256":FileAccess.get_sha256(before_path),"after_sha256":FileAccess.get_sha256(after_path),"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)}
	rows.append(row);print("ACTUAL OPTICAL PAIR ",JSON.stringify(row))
	fx.clear();fx.allowed=old_allowed
	paused=old_pause
	g.cinematic_clock_usec=Time.get_ticks_usec()
	RenderingServer.render_loop_enabled=false

func choose_crate()->Dictionary:
	var radius:=float(g.effective_spec().radius)
	for target in g.world.targets.get_children():
		if not target is DescentTarget or not is_instance_valid(target.moving_body) or target.kind!=0 or target.broken:continue
		var site:Vector3=target.moving_body.global_position
		if g.world.normal_at(site.x,site.z).y<.83:continue
		for heading_deg:float in [0.,15.,-15.,45.,-45.,90.,-90.,180.]:
			var h:=deg_to_rad(heading_deg)
			var direction:=Vector3(cos(h),0,sin(h))
			var p:=site-direction*(radius+2.4)
			p.y=CareerLaunchProfile.seated_y(g.world,p.x,p.z,g.effective_spec(),h)
			if g.world.normal_at(p.x,p.z).y<.83:continue
			var ray:=PhysicsRayQueryParameters3D.create(p,site,3)
			var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty() and hit.collider==target.moving_body:return {"target":target,"heading_deg":heading_deg,"distance":radius+2.4}
	return {}

func natural()->void:
	check(g.state=="READY" and g.stage_score==0,"actual ordinary career READY")
	g.launch()
	for i in 2400:
		await physics_frame
		if g.distance>4.0 and g.camera.lens.profile!="LAUNCH_WIDE":break
	check(g.state=="RUNNING" and g.distance>4.0,"normal legal launch actually moving")
	if g.state!="RUNNING" or g.camera.lens.profile=="LAUNCH_WIDE":return
	await capture("01-natural-rolling")
	# Prove the actual manual wide view while the ordinary tire is moving,
	# then restore the real automatic director before the later contact.
	# Camera-only input does not inject tire state or alter aim/power.
	for i in 8:
		if g.camera.manual==DescentCamera.Shot.DRONE:break
		var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true
		g._unhandled_input(key)
	await ticks(40)
	check(g.camera.manual==DescentCamera.Shot.DRONE and g.camera.shot==DescentCamera.Shot.DRONE,"real C input selects manual drone and does not change run")
	if g.camera.shot==DescentCamera.Shot.DRONE:await capture("03-manual-drone")
	for i in 8:
		if g.camera.manual==DescentCamera.Shot.DIRECTOR:break
		var key:=InputEventKey.new();key.keycode=KEY_C;key.pressed=true
		g._unhandled_input(key)
	await ticks(15)
	check(g.camera.manual==DescentCamera.Shot.DIRECTOR,"real C restores untouched automatic director before contact")
	for i in 18000:
		await physics_frame
		if not g.career_hits.hits.is_empty() or g.state!="RUNNING":break
	check(not g.career_hits.hits.is_empty() and g.stage_score>0,"normal actual accepted physical target contact")
	if g.career_hits.hits.is_empty():return
	# Real wall-clock director motion, not artificial camera state/score.
	RenderingServer.render_loop_enabled=true
	for i in 10:
		await process_frame
		await RenderingServer.frame_post_draw
		if g.impact_cinematic.active and g.camera.lens.profile=="IMPACT_MOVING_ORBIT" and g.impact_cinematic.elapsed>.35:break
	if g.state=="RUNNING":await capture("02-natural-contact")

func stage_crate()->void:
	for i in 6:
		g.career.progress.clean_stars[i]=3
		g.career.progress.clean_scores[i]=2000+i*500
	check(g._career_set_stage(0,Runtime.Progress.Mode.CAREER),"read-only staged career eligibility")
	g._select_tire(9);await ticks(6)
	check(g.career.selected_id=="heavy_truck","actual heavy tyre selected")
	var chosen:=choose_crate()
	check(not chosen.is_empty(),"existing authored crate and clear physical approach")
	if chosen.is_empty():return
	var target:DescentTarget=chosen.target
	var body:RigidBody3D=target.moving_body
	var heading:=deg_to_rad(float(chosen.heading_deg))
	var forward:=Vector3(cos(heading),0,sin(heading))
	g.aim_slider.value=chosen.heading_deg;g.power_slider.value=11
	g.launch();await ticks(2)
	check(g.stage_score==0 and g.career_hits.hits.is_empty(),"no score or hit before staged approach")
	var spec:Dictionary=g.effective_spec()
	var start:=body.global_position-forward*float(chosen.distance)
	start.y=CareerLaunchProfile.seated_y(g.world,start.x,start.z,spec,heading)
	var velocity:=forward.slide(g.world.normal_at(start.x,start.z)).normalized()*16.0
	g.tire.global_position=start;g.tire.rotation=Vector3(0,-heading,0)
	g.camera.manual=DescentCamera.Shot.DIRECTOR;g.camera.shot=DescentCamera.Shot.CHASE;g.camera.shot_age=3.0;g.camera.initialized=false
	g.camera.update_camera(.016,start,velocity,true,g.world)
	g.tire.linear_velocity=velocity
	g.tire.angular_velocity=g.tire.global_basis.z*(-CareerLaunchProfile.launch_spin(16.0,spec.radius))
	g.pre_contact_speed=16.0;g.pre_contact_dir=velocity.normalized()
	g.cinematic_clock_usec=Time.get_ticks_usec()
	for i in 500:
		await physics_frame
		if g.impact_cinematic.active or g.state!="RUNNING":break
	var seq:ImpactCinematic=g.impact_cinematic
	check(seq.active and g.career_hits.hits.has(target.target_id) and target.broken,"actual solver crate fracture and accepted score starts orbit")
	if not seq.active or not target.broken:return
	check(seq.bodies.size()==6 and g.world.debris.get_child_count()>=6,"actual six detached physical crate panels tracked")
	RenderingServer.render_loop_enabled=true
	for i in 18:
		await process_frame
		await RenderingServer.frame_post_draw
		if seq.active and seq.elapsed>.35 and g.camera.lens.profile=="IMPACT_MOVING_ORBIT":break
	check(seq.active and g.camera.lens.profile=="IMPACT_MOVING_ORBIT" and seq.elapsed>.25,"real director entering actual moving physical impact orbit")
	if seq.active:await capture("04-staged-real-crate-impact")

func source_sun_diagnostic()->void:
	var cam:DescentCamera=g.camera
	var sun:DirectionalLight3D
	for child in g.world.get_children():
		if child is DirectionalLight3D:sun=child;break
	if not is_instance_valid(sun):return
	var old_transform:=cam.global_transform
	# Separate labelled optical source diagnostic; NOT offered as gameplay.
	cam.global_position+=Vector3.UP*18.0
	var direction:=sun.global_basis.z.normalized()
	var right:=direction.cross(Vector3.UP).normalized()
	var view:Vector3=(direction-right*.26-Vector3.UP*.10).normalized()
	cam.look_at(cam.global_position+view)
	var count:=rows.size()
	await capture("05-actual-sky-source-diagnostic",true)
	if rows.size()==count:cam.global_transform=old_transform;return
	var optical:Dictionary=rows.back().optics
	check(CinematicLensFX.on_sensor(Vector2(float(optical.sun_uv[0]),float(optical.sun_uv[1]))) and optical.flare>.05,"actual authored direct sun is projected and geometrically visible")
	cam.global_transform=old_transform

func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-source-sha="):source=a.trim_prefix("--capture-source-sha=")
		if a=="--staged-crate":mode="staged-crate"
	var method:=RenderingServer.get_current_rendering_method()
	compatibility=method=="gl_compatibility"
	var driver:=RenderingServer.get_current_rendering_driver_name()
	var rd:=RenderingServer.get_rendering_device()
	var device:=rd.get_device_name() if rd else RenderingServer.get_video_adapter_name()
	if output.is_empty() or source.length()!=40 or DisplayServer.get_name()=="headless" or not method in ["gl_compatibility","forward_plus"]:quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	print("ACTUAL CINEMA DEVICE ",JSON.stringify({"renderer":method,"driver":driver,"device":device,"mode":mode}))
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false);settings.set_value("contact_shadows",false,false)
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(6)
	g.career.read_only=true
	check(g.lens_effects_enabled!=compatibility,"desktop native default on; Compatibility default off")
	if mode=="natural":await natural()
	else:await stage_crate()
	if not rows.is_empty():await source_sun_diagnostic()
	var f:=FileAccess.open(output.path_join("cinema-review.json"),FileAccess.WRITE)
	if f==null:quit(3);return
	f.store_string(JSON.stringify({"source_sha":source,"renderer":method,"driver":driver,"device":device,"approach":mode,"rows":rows,"failures":failures},"\t")+"\n");f.close()
	print("ACTUAL CINEMA GAMEPLAY QA ",rows.size()," pairs failures=",failures)
	g.trace.close()
	quit(1 if failures>0 or rows.is_empty() else 0)
