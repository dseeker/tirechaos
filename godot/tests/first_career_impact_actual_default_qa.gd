extends SceneTree
# Actual untouched default launch source qualification; native capture separate
# must use known prior exact physical route. No stage/launch/body writes.
var g:Node3D
var arm:String=""
var output:String=""
var revision:String=""
var expected_target:String=""
var checks:int=0
var failures:int=0
var rows:Array[Dictionary]=[]
var native_frames:Array[Dictionary]=[]
var first_tick:int=-1
var first_time:float=-1.
var before_ready:Dictionary={}
var first_observation:Dictionary={}
var start_process:int=0
var start_physics:int=0
var capture_from:int=-1
var capture_active:bool=false
var native:bool=false
var native_draws:int=0
var last_capture_tick:int=-100
var native_has_active:bool=false
const MAX_FIRST_TICK:int=300
func _initialize()->void:call_deferred("run")
func on_draw()->void:native_draws+=1
func check(ok:bool,label:String)->void:
	checks+=1;print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func arg(key:String)->String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key+"="):return a.trim_prefix(key+"=")
	return ""
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func actual_quality()->bool:
	return root.use_taa and root.msaa_3d==Viewport.MSAA_2X and is_equal_approx(root.scaling_3d_scale,1.) and DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.get_current_rendering_driver_name()=="vulkan"
func visual_witness()->Dictionary:
	var effects:int=0;var emitters:int=0;var actual_chips:Array[Dictionary]=[]
	for node in get_nodes_in_group(ImpactSpectacle.GROUP):
		if node.get_parent()!=g.world or not is_instance_valid(node):continue
		effects+=1
		if not node.actual_chip_sprite.is_empty():actual_chips.append(node.actual_chip_sprite.duplicate(true))
		for child in node.get_children():
			if child is CPUParticles3D and child.visible and child.is_visible_in_tree() and child.amount>0:
				emitters+=1
	var target_uv:Array=[]
	var visible_fragments:int=0
	for body in g.impact_cinematic.bodies:
		if not is_instance_valid(body):continue
		var point:Vector3=body.global_position
		var uv:Vector2=g.camera.unproject_position(point)/root.get_visible_rect().size
		if not g.camera.is_position_behind(point) and uv.is_finite() and Rect2(Vector2(.04,.04),Vector2(.92,.92)).has_point(uv):
			visible_fragments+=1
			if target_uv.size()<8:target_uv.append([uv.x,uv.y])
	var audio_active:int=0
	for voice in g.foley.voices:
		if is_instance_valid(voice) and voice.playing:audio_active+=1
	return {"actual_impact_nodes":effects,"actual_visible_particle_emitters":emitters,"actual_chip_meshes":actual_chips,"actual_framed_fragments":visible_fragments,"fragment_uv":target_uv,"actual_audio_playing":audio_active,"audio_events":g.foley.audio_events}
func state()->Dictionary:
	var tire:RigidBody3D=g.tire
	var sequence:ImpactCinematic=g.impact_cinematic
	var active:bool=sequence.active
	var framing:Dictionary=g.camera.impact_framing_last.duplicate(true) if active else {}
	var target:Vector3=sequence.last_target if active else Vector3.ZERO
	var tire_uv:Vector2=g.camera.unproject_position(tire.global_position)/root.get_visible_rect().size
	var target_uv:Vector2=g.camera.unproject_position(target)/root.get_visible_rect().size if active else Vector2.ZERO
	return {"tick":g.tick,"physics_tick":Engine.get_physics_frames()-start_physics,"process_frame":Engine.get_process_frames()-start_process,"time":g.time,"position":vec(tire.global_position),"linear":vec(tire.linear_velocity),"angular":vec(tire.angular_velocity),"score":g.stage_score,"hits":g.career_hits.hits.keys(),"state":g.state,"distance":g.distance,"camera":str(g.camera.global_transform),"camera_eye":vec(g.camera.global_position),"fov":g.camera.fov,"shot":int(g.camera.shot),"manual":g.camera.manual,"reduce_motion":g.camera.reduce_motion,"slow_enabled":g.slow_enabled,"first_used":g.first_career_contact_used,"automatic_count":g.automatic_cinematics_used,"cinematic_active":active,"cinematic_id":sequence.trigger_id,"first_sequence":active and sequence.first_career_contact,"elapsed":sequence.elapsed,"duration":sequence.sequence_duration,"factor":Engine.time_scale,"desired_factor":sequence.time_factor(),"tire_uv":[tire_uv.x,tire_uv.y],"target_uv":[target_uv.x,target_uv.y],"target_visible":active and g.camera.is_position_in_frustum(target),"target":vec(target),"paired":sequence.paired if active else false,"framing":framing,"lens":g.camera.lens_snapshot(),"handoff":sequence.handoff_safety.duplicate(true) if active else {}}
func capture(row:Dictionary)->void:
	var draw_before:int=native_draws
	await RenderingServer.frame_post_draw
	var actual:Dictionary=state()
	var img:=root.get_texture().get_image()
	var calls:int=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var tris:int=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	var good:bool=actual_quality() and img!=null and not img.is_empty() and img.get_size()==Vector2i(1280,720) and native_draws==draw_before+1 and calls>0 and tris>0 and root.get_camera_3d()==g.camera
	check(good,"actual native full source camera raster at real display frame")
	if not good:return
	var name:String="frame-%03d.png"%native_frames.size()
	var path:String=output.path_join(name)
	check(img.save_png(path)==OK,"actual native original PNG")
	native_frames.append({"file":name,"sha256":FileAccess.get_sha256(path),"draw":native_draws,"before":row,"actual":actual,"visual":visual_witness(),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"pixels":[1280,720],"taa":root.use_taa,"msaa":int(root.msaa_3d),"scale":root.scaling_3d_scale,"draw_calls":calls,"primitives":tris})
func write_result()->void:
	var f:=FileAccess.open(output.path_join("route.json"),FileAccess.WRITE)
	if f==null:failures+=1;return
	f.store_string(JSON.stringify({"revision":revision,"arm":arm,"expected_target":expected_target,"checks":checks,"failures":failures,"ready":before_ready,"first_tick":first_tick,"first_time":first_time,"first_observation":first_observation,"rows":rows,"native":native,"native_frames":native_frames,"editorial_accepted":false}));f.close()
func run()->void:
	output=arg("--capture-dir");revision=arg("--source-sha");arm=arg("--first-arm");expected_target=arg("--expected-target")
	capture_from=arg("--native-capture-from-tick").to_int() if not arg("--native-capture-from-tick").is_empty() else -1
	native=DisplayServer.get_name()!="headless"
	if output.is_empty() or revision.length()!=40 or expected_target.is_empty() or arm not in ["stock","first","negative"] or (native and (capture_from<1 or arm!="first")):quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	RenderingServer.frame_post_draw.connect(on_draw)
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 12:await physics_frame
	# Isolated actual fresh career profile, no user career writes. No change
	# to default launch controls, tire, target positions, settings or camera.
	g.career.read_only=true
	before_ready={"state":g.state,"biome":g.biome,"selected":g.career.selected_id,"career_mode":g.career.mode,"practice":g.practice_mode,"exploration":g.exploration_mode,"power_slider":g.power_slider.value,"power_min":g.power_slider.min_value,"power_max":g.power_slider.max_value,"speed":g.speed,"aim":g.aim,"aim_slider":g.aim_slider.value,"manual":g.camera.manual,"shot":int(g.camera.shot),"reduce_motion":g.camera.reduce_motion,"slow_enabled":g.slow_enabled,"position":vec(g.tire.global_position),"frozen":g.tire.freeze,"read_only":g.career.read_only,"score":g.stage_score,"hits":g.career_hits.hits.size(),"feedback_requested":FirstCareerImpactFeedback.enabled()}
	check(g.state=="READY" and g.biome==0 and g.career.selected_id=="child_bike" and g.career.mode==0 and not g.practice_mode and not g.exploration_mode and g.camera.manual==0 and not g.camera.reduce_motion and g.slow_enabled and g.tire.freeze and g.career_hits.hits.is_empty() and g.stage_score==0 and FirstCareerImpactFeedback.enabled()==(arm=="first"),"actual untouched named default clean career, no manual camera or comfort override")
	if native:check(actual_quality(),"actual full native quality required")
	if failures>0:write_result();quit(1);return
	start_process=Engine.get_process_frames();start_physics=Engine.get_physics_frames()
	g.launch() # existing genuine default legal launch, untouched power/aim
	check(g.state=="RUNNING" and not g.tire.freeze,"actual ordinary default launch accepted")
	for i in 1600:
		await process_frame
		if failures>0:break
		var row:=state()
		if rows.is_empty() or rows.back().tick!=row.tick:rows.append(row)
		if first_tick<0 and g.career_hits.hits.size()>0:
			first_tick=g.tick;first_time=g.time
			first_observation=row.duplicate(true)
			check(g.career_hits.hits.size()==1 and g.career_hits.hits.has(expected_target) and g.stage_score>0 and first_tick<=MAX_FIRST_TICK and first_time<=2.5,"actual first default physical scored target within 2.5 simulated seconds")
		if first_tick<0 and g.tick>MAX_FIRST_TICK:check(false,"untouched default did not hit before 2.5 seconds");break
		if native and not capture_active and g.tick>=capture_from:
			RenderingServer.render_loop_enabled=true;capture_active=true
		if native and capture_active and native_frames.size()<24 and (first_tick<0 or g.impact_cinematic.active or native_frames.size()<4):
			var active:bool=g.impact_cinematic.active
			if g.tick-last_capture_tick>=10 or (active and not native_has_active):
				last_capture_tick=g.tick
				native_has_active=native_has_active or active
				await capture(row)
		if first_tick>=0 and g.tick>=first_tick+120 and not g.impact_cinematic.active and is_equal_approx(Engine.time_scale,1.):
			check(g.distance>float(first_observation.distance)+.15,"actual tire continued after first hit and return to 1x")
			break
		if g.state!="RUNNING":check(false,"actual run ended before continuation");break
	check(first_tick>=0 and first_tick<=MAX_FIRST_TICK and first_time<=2.5 and g.career_hits.hits.has(expected_target),"actual first untouched default target, no fallback/staging")
	check(g.first_career_contact_used==(arm=="first") and not g.impact_cinematic.active and is_equal_approx(Engine.time_scale,1.) and g.camera.manual==0,"actual once-only source cue or stock, auto camera restored")
	if native:
		check(native_frames.size()>=4 and actual_quality(),"actual native visible source frames, not fake or downgraded")
	RenderingServer.render_loop_enabled=false
	g.trace.close()
	write_result();quit(1 if failures>0 else 0)
