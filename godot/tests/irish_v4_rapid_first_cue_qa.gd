extends SceneTree
# Short native natural default first-cue raster: no gameplay or camera writes.
# READY/pre-contact pixels flush immediately outside active clock; active cue
# pixels are buffered only until actual automatic return, then persisted.
# This is intentionally separate from the untouched 10s qualification.
var g:Node3D
var output:String=""
var revision:String=""
var expected_target:String=""
var checks:int=0
var failures:int=0
var rows:Array[Dictionary]=[]
var native_frames:Array[Dictionary]=[]
var images:Array[Image]=[]
var first_tick:int=-1
var first_time:float=-1.
var before_ready:Dictionary={}
var first_observation:Dictionary={}
var start_process:int=0
var start_physics:int=0
var native_draws:int=0
var bins:Dictionary={}
var captured_pre:=false
var captured_return:=false
var persisted_frames:int=0
const PROGRESS:="user://descent_career_v2.cfg"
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
func save_digest()->String:
	return FileAccess.get_sha256(PROGRESS) if FileAccess.file_exists(PROGRESS) else "absent"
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

func capture(row:Dictionary,label:String)->void:
	if native_frames.size()>=24:return
	var draw_before:int=native_draws
	RenderingServer.render_loop_enabled=true
	await RenderingServer.frame_post_draw
	var actual:Dictionary=state()
	var img:=root.get_texture().get_image()
	var calls:int=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var tris:int=root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
	var good:bool=actual_quality() and img!=null and not img.is_empty() and img.get_size()==Vector2i(1280,720) and native_draws==draw_before+1 and calls>0 and tris>0 and root.get_camera_3d()==g.camera
	check(good,"actual native full source camera raster "+label)
	if not good:return
	var name:String="frame-%03d-%s.png"%[native_frames.size(),label]
	images.append(img)
	native_frames.append({"file":name,"label":label,"draw":native_draws,"before":row,"actual":actual,"visual":visual_witness(),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"pixels":[1280,720],"taa":root.use_taa,"msaa":int(root.msaa_3d),"scale":root.scaling_3d_scale,"draw_calls":calls,"primitives":tris})
	if actual.first_sequence and bool(actual.cinematic_active):
		var bin:=clampi(floori(8.0*float(actual.elapsed)/maxf(float(actual.duration),.01)),0,7)
		bins[bin]=true
func flush_images()->void:
	for i in range(persisted_frames,images.size()):
		var p:String=output.path_join(native_frames[i].file)
		check(images[i].save_png(p)==OK,"actual native original PNG "+native_frames[i].file)
		native_frames[i]["sha256"]=FileAccess.get_sha256(p)
	persisted_frames=images.size()
func write_result(initial_digest:String,ledger:Dictionary)->void:
	flush_images()
	var f:=FileAccess.open(output.path_join("route.json"),FileAccess.WRITE)
	if f==null:failures+=1;return
	f.store_string(JSON.stringify({"revision":revision,"expected_target":expected_target,"checks":checks,"failures":failures,"ready":before_ready,"first_tick":first_tick,"first_time":first_time,"first_observation":first_observation,"rows":rows,"ledger":ledger,"save_before":initial_digest,"save_after":save_digest(),"native":true,"native_frames":native_frames,"captured_phase_bins":bins.keys(),"editorial_accepted":false,"scope":"rapid actual first-cue only; not 10-second route qualification"}));f.close()
func run()->void:
	output=arg("--capture-dir");revision=arg("--source-sha");expected_target=arg("--expected-target")
	if output.is_empty() or revision.length()!=40 or DisplayServer.get_name()=="headless" or OS.get_environment("IRISH_NATIVE_ROUTE_ISOLATED")!="1":quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	RenderingServer.frame_post_draw.connect(on_draw)
	var initial_digest:=save_digest()
	check(initial_digest=="absent" and not FileAccess.file_exists(PROGRESS+".previous") and not FileAccess.file_exists("user://descent_scores.cfg"),"actual fresh disposable profile, no career state")
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);current_scene=g
	for i in 12:await physics_frame
	if not is_instance_valid(g.world) or not is_instance_valid(g.tire):quit(3);return
	before_ready={"state":g.state,"biome":g.biome,"selected":g.career.selected_id,"career_mode":g.career.mode,"practice":g.practice_mode,"exploration":g.exploration_mode,"power_slider":g.power_slider.value,"speed":g.speed,"aim":g.aim,"aim_slider":g.aim_slider.value,"manual":g.camera.manual,"shot":int(g.camera.shot),"position":vec(g.tire.global_position),"frozen":g.tire.freeze,"score":g.stage_score,"hits":g.career_hits.hits.size(),"feedback_requested":FirstCareerImpactFeedback.enabled(),"clock_requested":ExperimentalFeatures.runtime_requested(&"impact_physics_clock_review"),"afternoon":g.world.irish_meadow_afternoon_active,"handheld":SkateCameraRig.handheld_enabled(),"standoff":ExperimentalFeatures.runtime_requested(&"skate_standoff_review"),"ordinary_mount_m":g.camera.skate.handheld_ordinary_range_m}
	check(g.state=="READY" and g.next_gen_career and g.biome==0 and g.career.selected_id=="child_bike" and g.career.mode==0 and not g.practice_mode and not g.exploration_mode and not g.career.progress.developer_sandbox and g.camera.manual==0 and not g.camera.reduce_motion and g.slow_enabled and g.tire.freeze and g.career_hits.hits.is_empty() and g.stage_score==0 and FirstCareerImpactFeedback.enabled(),"actual fresh normal child Ireland READY")
	check(g.career.progress.available_tires()==["child_bike"] and is_equal_approx(g.speed,12.) and is_equal_approx(g.power_slider.value,12.) and is_zero_approx(g.aim) and is_zero_approx(g.aim_slider.value) and g.launch_button.visible and not g.launch_button.disabled,"actual untouched default 12m/s and zero aim controls")
	check(not bool(before_ready.clock_requested) and not bool(before_ready.afternoon) and bool(before_ready.handheld) and bool(before_ready.standoff) and absf(float(before_ready.ordinary_mount_m)-2.35)<.0001,"actual stock clock/cloud-rich sky plus grounded handheld standoff")
	check(actual_quality(),"actual full native quality required")
	if failures>0:write_result(initial_digest,{});quit(1);return
	start_process=Engine.get_process_frames();start_physics=Engine.get_physics_frames()
	await capture(state(),"ready")
	RenderingServer.render_loop_enabled=false
	flush_images()
	start_process=Engine.get_process_frames();start_physics=Engine.get_physics_frames()
	var key:=InputEventKey.new();key.pressed=true;key.keycode=KEY_SPACE
	g._unhandled_input(key)
	check(g.state=="RUNNING" and is_equal_approx(g.tire.linear_velocity.length(),12.) and not g.tire.freeze,"actual ordinary real Space launch accepted")
	for i in 20000:
		await process_frame
		var row:=state()
		if rows.is_empty() or rows.back().process_frame!=row.process_frame:rows.append(row)
		if first_tick<0 and g.career_hits.hits.size()>0:
			first_tick=g.tick;first_time=g.time;first_observation=row.duplicate(true)
			check(g.career_hits.hits.size()==1 and g.stage_score>0 and first_tick<=300 and first_time<=2.5,"actual first default physical scored target within 2.5 simulated seconds")
			if not expected_target.is_empty():check(g.career_hits.hits.has(expected_target),"actual expected default target")
		var active:bool=g.impact_cinematic.active and g.impact_cinematic.first_career_contact
		if active:
			RenderingServer.render_loop_enabled=true
			var bin:=clampi(floori(8.0*g.impact_cinematic.elapsed/maxf(g.impact_cinematic.sequence_duration,.01)),0,7)
			if not bins.has(bin):await capture(row,"first-phase-%02d"%bin)
		else:
			if not captured_pre and first_tick<0 and row.physics_tick>=36:
				await capture(row,"before-contact");captured_pre=true
				if not g.impact_cinematic.active:flush_images()
			elif first_tick>=0 and g.first_career_contact_used and not g.impact_cinematic.active and not captured_return:
				await capture(row,"auto-return");captured_return=true
			RenderingServer.render_loop_enabled=false
		if captured_return:
			# Actual cue is over; durable evidence now, no 10s render burden.
			rows.append(state())
			flush_images()
			break
		if row.physics_tick>=420 or g.state!="RUNNING":
			RenderingServer.render_loop_enabled=false
			rows.append(state())
			break
	check(first_tick>=0 and first_tick<=300 and first_time<=2.5,"actual early first default contact")
	check(g.first_career_contact_used and captured_return and g.camera.manual==0,"actual once-only first cue and automatic camera return")
	check(g.career_hits.launches==1 and g.tire.global_position.is_finite() and g.tire.linear_velocity.is_finite(),"actual one legal launch and finite body")
	check(native_frames.size()>=4 and actual_quality(),"actual genuine native visible original frames")
	var ledger:Dictionary=g.career_hits.hits.duplicate(true)
	g.trace.close()
	RenderingServer.render_loop_enabled=false
	write_result(initial_digest,ledger);quit(1 if failures>0 else 0)
