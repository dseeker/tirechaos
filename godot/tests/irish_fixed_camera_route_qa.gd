extends SceneTree
## Real ordinary clean-career natural route. Only actual player controls;
## no injected hit, score, position, velocity, camera phase or terrain.
const CompositePolicy=preload("res://tests/irish_composite_qa_policy.gd")
var game:Node3D
var failures:=0
var checks:=0
var native_dir:=""
var native_receipts:Array[Dictionary]=[]
var native_keys:Dictionary={}
var owner_start:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func key(code:Key)->void:
	var e:=InputEventKey.new();e.pressed=true;e.keycode=code;game._unhandled_input(e)
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func tf(t:Transform3D)->Array:return [v(t.basis.x),v(t.basis.y),v(t.basis.z),v(t.origin)]
func _native_capture()->void:
	if native_dir.is_empty() or not is_instance_valid(game) or not is_instance_valid(game.tire) or not is_instance_valid(game.fixed_camera_presentation.proxy):return
	var key:=""
	if game.state=="READY":key="ready_actual"
	elif game.impact_cinematic.active:
		var elapsed:float=game.impact_cinematic.elapsed
		if elapsed>=.25 and elapsed<.55:key="actual_impact_close"
		elif elapsed>=.85 and elapsed<1.10:key="actual_impact_orbit"
	elif game.state=="RUNNING" and game.first_career_contact_used:key="actual_return_skate"
	if key.is_empty() or native_keys.has(key):return
	var image:Image=root.get_texture().get_image()
	if image==null or image.is_empty():return
	var path:=native_dir+"/"+key+".png"
	if image.save_png(path)!=OK:return
	native_keys[key]=true
	var view:Camera3D=game.fixed_camera_presentation.proxy
	native_receipts.append({"key":key,"file":path,"actual_process_frame":Engine.get_process_frames(),"actual_physics_frame":Engine.get_physics_frames(),"actual_render_pose":tf(view.global_transform),"actual_owner_pose":tf(game.camera.global_transform),"actual_width":image.get_width(),"actual_height":image.get_height(),"actual_fov":view.fov,"actual_profile":game.camera.lens.profile,"actual_score":game.stage_score})
func save_digest()->String:return FileAccess.get_sha256("user://descent_career_v2.cfg") if FileAccess.file_exists("user://descent_career_v2.cfg") else "absent"
func sample(step:int,start_active:int,start_skips:int)->Dictionary:
	var gate:FixedSpaceCinematicGate=game.fixed_space_cinematic_gate
	var basis:Basis=game.tire.global_transform.basis
	var actual_camera:Dictionary={}
	if game._fixed_camera_presentation_enabled():
		actual_camera={"actual_absolute_rig_tick":game.fixed_camera_presentation.tick_count,"actual_relative_rig_tick":game.fixed_camera_presentation.tick_count-owner_start,"actual_owner_transform":tf(game.camera.global_transform),"actual_owner_shot":game.camera.shot,"actual_owner_lens":game.camera.lens_snapshot(),"actual_owner_director":game.camera.director_snapshot(),"actual_owner_is_current":game.camera.current,"actual_render_view_is_current":is_instance_valid(game.fixed_camera_presentation.proxy) and game.fixed_camera_presentation.proxy.current}
	return {"actual_fixed_camera":actual_camera,"active_step":gate.active_step-start_active,"skips":gate.skipped_steps-start_skips,"orientation":[v(basis.x),v(basis.y),v(basis.z)],"sleeping":game.tire.sleeping,"space_active":PhysicsServer3D.space_is_active(game.get_world_3d().space),"step":step,"position":v(game.tire.global_position),"velocity":v(game.tire.linear_velocity),"angular":v(game.tire.angular_velocity),"score":game.stage_score,"hits":game.career_hits.hits.size(),"state":game.state,
		"game_s":game.time,"time_scale":Engine.time_scale,"elapsed":game.impact_cinematic.elapsed,"active":game.impact_cinematic.active,"slow_remaining":game.slow_time,"cinematic_factor":game.cinematic_factor}
func run()->void:
	var arm:="positive";var mode:="auto";var heading:=0;var fps:=120
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--clock-arm="):arm=arg.trim_prefix("--clock-arm=")
		if arg.begins_with("--clock-case="):mode=arg.trim_prefix("--clock-case=")
		if arg.begins_with("--clock-heading="):heading=arg.trim_prefix("--clock-heading=").to_int()
		if arg.begins_with("--clock-fps-label="):fps=arg.trim_prefix("--clock-fps-label=").to_int()
		if arg.begins_with("--fixed-camera-native-dir="):native_dir=arg.trim_prefix("--fixed-camera-native-dir=")
	var expected:=arm=="positive"
	check(arm in ["stock","positive","negative"] and mode in ["auto","manual_before","manual_cut","comfort","pause","retry"] and heading in [-25,0,25] and fps in [30,60,120],"predeclared actual context")
	check(OS.get_environment("IRISH_CLOCK_QA_ISOLATED")=="1" and "irish-clock-qa" in OS.get_environment("XDG_DATA_HOME") and save_digest()=="absent" and not FileAccess.file_exists("user://tirechaos-settings.cfg"),"actual isolated disposable profile")
	if failures>0:quit(2);return
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	if not native_dir.is_empty():
		check(DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus" and DirAccess.make_dir_recursive_absolute(native_dir)==OK,"actual requested native Forward+ capture directory")
		RenderingServer.frame_post_draw.connect(_native_capture)
	for i in 12:await physics_frame
	if not is_instance_valid(game.world) or not is_instance_valid(game.tire):check(false,"actual Ireland loaded");quit(2);return
	check(game.next_gen_career and game.biome==0 and game.state=="READY" and game.career.mode==0 and game.career.selected_id=="child_bike" and game.tire.freeze,"actual ordinary child Ireland READY")
	var composite:=CompositePolicy.receipt(game,"positive")
	check(bool(composite.valid),"actual full composite common configuration")
	check(not ExperimentalFeatures.runtime_requested(&"impact_physics_clock_review") and ExperimentalFeatures.runtime_requested(&"impact_fixed_space_gate_review") and ExperimentalFeatures.runtime_requested(&"irish_fixed_camera_presentation_review")==expected and ExperimentalFeatures.cli_decision(&"irish_fixed_camera_presentation_review")==(null if arm=="stock" else expected),"actual requested independent clock policy")
	check(game._fixed_space_cinematic_gate_enabled() and game._physics_cinematic_clock_enabled() and game._fixed_camera_presentation_enabled()==expected and Engine.physics_ticks_per_second==120 and is_equal_approx(game.speed,12.) and is_zero_approx(game.aim),"actual runtime owner and legal default control")
	if mode=="manual_before":
		key(KEY_C)
		check(game.camera.manual!=0,"actual player-selected manual camera before release")
	if heading!=0:game.aim_slider.value=float(heading)
	check(is_equal_approx(rad_to_deg(game.aim),float(heading)),"actual user heading selection")
	var start_position:Vector3=game.tire.global_position
	key(KEY_SPACE)
	check(game.state=="RUNNING" and is_equal_approx(game.tire.linear_velocity.length(),12.),"one legal real launch")
	var start_tick:=Engine.get_physics_frames()
	var start_process:=Engine.get_process_frames()
	owner_start=game.fixed_camera_presentation.tick_count
	if expected:check(is_instance_valid(game.fixed_camera_presentation.proxy) and game.fixed_camera_presentation.proxy.current and not game.camera.current and is_instance_valid(game.fixed_camera_presentation.proxy_exposure) and game.fixed_camera_presentation.proxy_exposure!=game.world.exposure,"actual independent current render camera and duplicated physical exposure")
	else:check(not is_instance_valid(game.fixed_camera_presentation.proxy) and game.camera.current,"stock/explicit negative existing current camera intact")
	var start_active:int=game.fixed_space_cinematic_gate.active_step
	var start_skips:int=game.fixed_space_cinematic_gate.skipped_steps
	var rows:Array[Dictionary]=[sample(0,start_active,start_skips)]
	var control_receipt:Dictionary={}
	var acted:=false
	for i in range(1,1201):
		await physics_frame
		if mode in ["manual_cut","comfort","pause","retry"] and not acted and game.impact_cinematic.active and game.impact_cinematic.elapsed>=.25:
			acted=true
			var before:float=game.impact_cinematic.elapsed
			var factor:float=Engine.time_scale
			var authored_factor:float=game.cinematic_factor
			control_receipt={"actual_before_elapsed":before,"actual_before_scale":factor,"actual_authored_factor":authored_factor,"actual_at_tick":Engine.get_physics_frames()-start_tick}
			match mode:
				"manual_cut":
					key(KEY_C)
					for j in 3:await physics_frame
					check(game.camera.manual!=0 and not game.impact_cinematic.active and is_equal_approx(Engine.time_scale,1.),"actual manual camera cancellation releases time scale")
				"comfort":
					var settings:=root.get_node_or_null("PlayerSettings")
					check(is_instance_valid(settings) and bool(settings.set_value("reduce_motion",true,false)),"actual runtime user comfort preference")
					for j in 3:await physics_frame
					check(game.camera.reduce_motion and not game.impact_cinematic.active and is_equal_approx(Engine.time_scale,1.),"actual comfort cancellation releases time scale")
				"pause":
					key(KEY_P)
					for j in 12:await physics_frame
					control_receipt["actual_paused_elapsed"]=game.impact_cinematic.elapsed
					control_receipt["actual_paused_scale"]=Engine.time_scale
					check(game.paused and game.tire.freeze and game.impact_cinematic.elapsed==before and is_equal_approx(Engine.time_scale,1.),"actual pause freezes clock and restores UI time scale")
					key(KEY_P)
					check(not game.paused and not game.tire.freeze and is_equal_approx(Engine.time_scale,1.),"actual resume retains fixed engine time scale")
					control_receipt["actual_resumed_scale"]=Engine.time_scale
				"retry":
					key(KEY_R)
					for j in 12:await physics_frame
					check(game.state=="READY" and game.tire.freeze and not game.impact_cinematic.active and game.impact_cinematic.elapsed==0. and game.slow_time==0. and is_equal_approx(Engine.time_scale,1.),"actual player retry cleans all cinematic clock state")
			control_receipt["actual_after_scale"]=Engine.time_scale
			control_receipt["actual_after_active"]=game.impact_cinematic.active
			if mode=="retry":break
		if i>0:rows.append(sample(i,start_active,start_skips))
		if game.state!="RUNNING":break
	if mode in ["manual_cut","comfort","pause","retry"]:check(acted,"actual active real impact found for requested control case")
	if mode!="retry":
		check(game.career_hits.launches==1 and game.tire.global_position.is_finite() and game.tire.linear_velocity.is_finite(),"actual physical single-launch state")
		var ongoing:bool=game.impact_cinematic.active or game.wildlife_orbit.active or game.slow_time>0.
		check(is_equal_approx(Engine.time_scale,1.),"actual terminal fixed engine scale when gated; stock unchanged")
		if mode in ["auto","manual_before"]:
			check(rows.size()==1201 and int(rows[-1].active_step)+int(rows[-1].skips)==1200,"actual distinct permitted and withheld engine steps")
			check(int(rows[-1].skips)>0 if mode=="auto" else int(rows[-1].skips)==0,"actual pulse withholding only during genuine automatic cinematic")
			for k in range(1,rows.size()):
				var prev:Dictionary=rows[k-1];var cur:Dictionary=rows[k]
				if int(cur.active_step)==int(prev.active_step):
					if cur.position!=prev.position or cur.orientation!=prev.orientation or cur.velocity!=prev.velocity or cur.angular!=prev.angular or cur.sleeping!=prev.sleeping or cur.game_s!=prev.game_s:
						check(false,"withheld step mutated actual physical state "+str(k));break
			check(is_equal_approx(Engine.time_scale,1.),"actual withheld mode leaves global scale one")
			if expected:
				check(rows[-1].actual_fixed_camera.actual_relative_rig_tick==1200 and rows.all(func(r):return not bool(r.actual_fixed_camera.actual_owner_is_current) and bool(r.actual_fixed_camera.actual_render_view_is_current)),"actual canonical rig advances all1200 unscaled ticks, separate actual current render camera")
		if mode=="auto":check(game.first_career_contact_used,"actual first real solver impact triggered director")
	check(not FileAccess.file_exists("user://tirechaos-settings.cfg"),"no profile settings write")
	var out:Dictionary={"arm":arm,"case":mode,"heading":heading,"fps_label":fps,"actual_physics_hz":Engine.physics_ticks_per_second,
		"actual_physics_ticks":Engine.get_physics_frames()-start_tick,"actual_process_frames":Engine.get_process_frames()-start_process,"actual_clock_owner":true,"actual_camera_owner":expected,"actual_native_receipts":native_receipts,
		"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"actual_start_position":v(start_position),"actual_rows":rows,"actual_control":control_receipt,"score":game.stage_score,
		"ledger":game.career_hits.hits.duplicate(true),"state":game.state,"save_after":save_digest(),"checks":checks,"failures":failures}
	if not native_dir.is_empty():
		if RenderingServer.frame_post_draw.is_connected(_native_capture):RenderingServer.frame_post_draw.disconnect(_native_capture)
		check(native_keys.has("ready_actual") and native_keys.has("actual_impact_close") and native_keys.has("actual_impact_orbit") and native_keys.has("actual_return_skate"),"actual native pixels for READY, impact orbit and return")
		out.checks=checks;out.failures=failures
	print("IRISH_FIXED_CAMERA_ROUTE "+JSON.stringify(out))
	game.fixed_camera_presentation.close(game.camera)
	game.trace.close()
	Engine.time_scale=1.
	quit(0 if failures==0 else 1)
