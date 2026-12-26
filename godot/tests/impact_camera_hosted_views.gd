extends SceneTree
# Controlled local staging in existing Irish scene: explicit eligible tyre,
# start position, speed and normal chase initialization; no target, signal,
# contact or score injection. All captured impact/return frames are live.
const Runtime=preload("res://scripts/career_runtime.gd")
var g:Node3D
var output:=""
var source_sha:=""
var review_case:=""
var variant:=""
var rows:Array[Dictionary]=[]
var failures:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func snap(label:String)->void:
	var cam:DescentCamera=g.camera
	var seq:ImpactCinematic=g.impact_cinematic
	var p:Vector3=g.tire.global_position
	var vp:=root.get_visible_rect().size
	var screen:=cam.unproject_position(p)
	var screen_edge:=cam.unproject_position(p+cam.global_basis.x*float(g.effective_spec().radius))
	var fragments:Array=[]
	for body in g.world.debris.get_children():
		if body is RigidBody3D:
			fragments.append({"position":LabTrace.vec(body.global_position),"velocity":LabTrace.vec(body.linear_velocity),"mass":body.mass,"framed":cam.is_position_in_frustum(body.global_position)})
	var bursts:Array=[]
	for burst in get_nodes_in_group(ImpactSpectacle.GROUP):
		if not burst is ImpactSpectacle or burst.get_child_count()<3:continue
		var dust:CPUParticles3D=burst.get_child(0)
		var chips:CPUParticles3D=burst.get_child(1)
		var mat:ShaderMaterial=dust.mesh.material
		var tint:Color=mat.get_shader_parameter("tint")
		bursts.append({"dust_alpha":tint.a,"dust_quad_m":dust.mesh.size.x,"dust_count":dust.amount,"chips":chips.amount,"age":burst.age})
	var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var im:=root.get_texture().get_image()
	if im==null or im.is_empty() or im.get_size()!=Vector2i(480,270) or draws<=0 or primitives<=0:
		failures+=1;printerr("Invalid actual frame ",label);return
	var path:=output.path_join(label+".png")
	if im.save_png(path)!=OK:failures+=1;return
	var row:={"name":label,"clock_usec":Time.get_ticks_usec(),"simulation_s":g.time,"tire":LabTrace.vec(p),"velocity":LabTrace.vec(g.tire.linear_velocity),"score":g.stage_score,"hits":g.career_hits.hits.size(),"active":seq.active,"sequence_elapsed_s":seq.elapsed,"time_factor":Engine.time_scale,"shot":cam.shot,"camera_world":LabTrace.vec(cam.global_position),"focus":LabTrace.vec(seq.last_focus),"tracked_target":LabTrace.vec(seq.last_target),"tracked_id":seq.trigger_id,"attached_panels":seq.bodies.size(),"paired":seq.paired,"focal_mm":cam.lens.focal_mm,"tire_framed":cam.is_position_in_frustum(p),"tire_screen_xy":[screen.x/vp.x,screen.y/vp.y],"tire_projected_diameter_px":screen.distance_to(screen_edge)*2.,"fragments":fragments,"bursts":bursts,"rolling":g.terrain_fx.rolling_dust_snapshot(),"draws":draws,"primitives":primitives,"sha256":FileAccess.get_sha256(path)}
	rows.append(row);print("ACTUAL IMPACT VIEW ",JSON.stringify(row))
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
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-source-sha="):source_sha=a.trim_prefix("--capture-source-sha=")
		if a.begins_with("--review-case="):review_case=a.trim_prefix("--review-case=")
		if a.begins_with("--variant="):variant=a.trim_prefix("--variant=")
	var method:=RenderingServer.get_current_rendering_method()
	var driver:=RenderingServer.get_current_rendering_driver_name()
	var rd:=RenderingServer.get_rendering_device()
	var device:=rd.get_device_name() if rd else RenderingServer.get_video_adapter_name()
	var native:=review_case=="crate"
	if output.is_empty() or source_sha.length()!=40 or DisplayServer.get_name()=="headless" or not variant in ["baseline","candidate"] or not review_case in ["crate","small"] or (native and (method!="forward_plus" or driver!="vulkan" or rd==null)) or (not native and method!="gl_compatibility") or not ("llvmpipe" in device.to_lower() or "lavapipe" in device.to_lower()):quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	print("ACTUAL IMPACT DEVICE ",JSON.stringify({"renderer":method,"driver":driver,"device":device,"case":review_case,"variant":variant}))
	RenderingServer.render_loop_enabled=false
	# Fail closed on a fixture coroutine error rather than holding a runner.
	create_timer(130.,true,false,true).timeout.connect(func():printerr("VISUAL REVIEW real-time watchdog");quit(9))
	print("VISUAL REVIEW stage: instantiate")
	var settings:=root.get_node("PlayerSettings")
	settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false);settings.set_value("contact_shadows",false,false)
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(6)
	g.career.read_only=true
	for i in 6:
		g.career.progress.clean_stars[i]=3
		g.career.progress.clean_scores[i]=2000+i*500
	print("VISUAL REVIEW stage: actual in-memory fixture profile")
	if not g._career_set_stage(0,Runtime.Progress.Mode.CAREER):quit(3);return
	g._select_tire(9 if native else 0)
	await ticks(6)
	print("VISUAL REVIEW stage: actual tyre selected ",g.career.selected_id)
	var chosen:Dictionary={}
	if native:chosen=_choose_crate()
	else:
		var t:DescentTarget=g.world.targets.get_node_or_null("B0-LIGHT-01")
		if is_instance_valid(t) and is_instance_valid(t.light_body):chosen={"target":t,"heading_deg":15.,"distance":1.35}
	if chosen.is_empty():printerr("No real authored contact fixture available");quit(4);return
	var target:DescentTarget=chosen.target
	var target_id:String=target.target_id
	var body:RigidBody3D=target.moving_body if native else target.light_body
	var heading:=deg_to_rad(float(chosen.heading_deg))
	var forward:=Vector3(cos(heading),0,sin(heading))
	var speed:=16.0 if native else 13.0
	g.aim_slider.value=chosen.heading_deg;g.power_slider.value=11
	g.launch();await ticks(2)
	if g.stage_score!=0 or not g.career_hits.hits.is_empty() or g.state!="RUNNING":quit(5);return
	var spec:Dictionary=g.effective_spec()
	var start:=body.global_position-forward*float(chosen.distance)
	start.y=CareerLaunchProfile.seated_y(g.world,start.x,start.z,spec,heading)
	var velocity:=forward.slide(g.world.normal_at(start.x,start.z)).normalized()*speed
	g.tire.freeze=true
	g.tire.global_position=start;g.tire.rotation=Vector3(0,-heading,0)
	# Normal chase setup is deliberate pre-impact staging, not manual orbit
	# or an altered camera after contact. Game remains in automatic mode.
	g.camera.manual=DescentCamera.Shot.DIRECTOR;g.camera.shot=DescentCamera.Shot.CHASE;g.camera.shot_age=3.0;g.camera.initialized=false
	g.camera.update_camera(.016,start,velocity,true,g.world)
	for c in g.find_children("*","CanvasLayer",true,false):c.visible=false
	print("VISUAL REVIEW stage: pre-impact actual camera warmup target ",target_id," start ",start)
	paused=true
	RenderingServer.render_loop_enabled=true
	for i in 14:
		await process_frame
		await RenderingServer.frame_post_draw
	print("VISUAL REVIEW stage: framebuffer warmup complete")
	snap("00-staged-approach")
	paused=false
	g.tire.freeze=false
	g.tire.linear_velocity=velocity
	g.tire.angular_velocity=g.tire.global_basis.z*(-CareerLaunchProfile.launch_spin(speed,spec.radius))
	g.pre_contact_speed=speed;g.pre_contact_dir=velocity.normalized()
	g.cinematic_clock_usec=Time.get_ticks_usec()
	print("VISUAL REVIEW stage: physical release")
	var was_active:=false
	var had_actual_hit:=false
	var i:=0
	var last_elapsed:=-100.
	var elapsed_real:=0.0
	var end_start:=Time.get_ticks_usec()
	var after:=0
	# Capture each rendered cinematic frame; software timing may differ
	# across variants. No fixed virtual timestep or injected camera clock.
	while Time.get_ticks_usec()-end_start<25000000:
		await process_frame
		await RenderingServer.frame_post_draw
		var seq:ImpactCinematic=g.impact_cinematic
		if seq.active:
			was_active=true
			if not g.career_hits.hits.has(target_id):printerr("Unexpected shot trigger");quit(6);return
			had_actual_hit=true
			if seq.elapsed-last_elapsed>=.10 or i==0:
				snap("impact_%02d"%i);i+=1;last_elapsed=seq.elapsed
		elif was_active:
			if after==0:
				snap("99-return-follow")
				after+=1
			break
		elif g.state!="RUNNING":break
	if not had_actual_hit or not was_active or g.impact_cinematic.active or absf(g.impact_cinematic.elapsed-4.0)>.02 or not is_equal_approx(Engine.time_scale,1.0) or g.camera.shot!=DescentCamera.Shot.CHASE or rows.size()<5:printerr("No complete real impact orbit, rows=",rows.size()," state=",g.state," elapsed=",g.impact_cinematic.elapsed);quit(7);return
	var doc:={"renderer":method,"driver":driver,"device":device,"source_sha":source_sha,"review_case":review_case,"variant":variant,"staged_approach_not_natural":true,"game_camera_only_after_release":true,"target_id":target_id,"tire_id":g.career.selected_id,"tire_mass_kg":g.tire.mass,"staged_speed_mps":speed,"staged_heading_deg":chosen.heading_deg,"staged_position":LabTrace.vec(start),"rows":rows}
	var f:=FileAccess.open(output.path_join("impact-review.json"),FileAccess.WRITE)
	if f==null:quit(8);return
	f.store_string(JSON.stringify(doc,"\t")+"\n");f.close()
	g.trace.close()
	quit(1 if failures>0 else 0)
