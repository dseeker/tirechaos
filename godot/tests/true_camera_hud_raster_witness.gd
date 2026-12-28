extends SceneTree
## Editor QA only: actual shipped game HUD and camera, no forced refresh or
## synthetic render. Stage the tire once on actual swept authored crate route.
## Independent pixel reader must still inspect actual drawn glyphs.
const Runtime=preload("res://scripts/career_runtime.gd")
const Route=preload("res://tests/dynamic_crate_route.gd")
const Framing=preload("res://scripts/impact_framing.gd")
const RUNTIME_SHA:="94bc2bf26c6c6eb63ac46cd0881c83748e37e511"
const PIN:={"scripts/descent.gd":"24a7320af1e5e59d22daecba26e95024792133e9df553887cf3b895141bdd8b5","scripts/descent_hud_art.gd":"9b92b99110f26bfc228b53491fff4bdd0a3648ddb99b425291ddd21a45392a6f","scripts/cinematic_hud_art.gd":"79e8ab280c59e0a07401f691249cff68954545829cc6b994cafe11872589b039","scripts/descent_camera.gd":"dbfe8923761421a0594ef3e3746538ce7299f6ff4f0c08be455f4a567b033700","scripts/impact_cinematic.gd":"efc13bf712218c6593d851fcd6e63e63667879019587c2930b66ff47528e8842","scripts/career_movable_prop.gd":"37c2e320aa83fcb113dd92b270ba688c272adbb9f1b44aa2a579dc94bf2e663c","scripts/lab_trace.gd":"8f18d81a4e8ac099e4b197366949913c7c75d1bbb611915269d868b8853ffd2b","scripts/hud_motion_review.gd":"e01f82f6fc8a16c4c242bddbc516945f372029ae9de140148a4ebc4258366a39","tests/dynamic_crate_route.gd":"092a0ff52dc95f37e2e555673fed79e84d876ed6333c4b9de04a77a7b7e6a771"}
const REQUIRED:=["ordinary_skate","enter_orbit","slow_orbit","resume_mid","resume_late","restored_skate","manual_hero"]
const SPEED:=100./3.6
var g:Node3D
var output:=""
var source_sha:=""
var style:=""
var arm:=""
var expected_size:=Vector2i.ZERO
var trace_path:=""
var target_id:=""
var route:Dictionary={}
var observer:Observer
var failures:Array[String]=[]
var row_by_phase:Dictionary={}
var pending:Dictionary={}
var records:Array[Dictionary]=[]
var seen_actual_orbit:=false
var manual_sent:=false
var release_tick:=-1
var old_render:=true
var original_scale:=1.0
var source_hashes:Dictionary={}
class Observer extends Node:
	var witness:SceneTree
	func _process(_delta:float)->void:witness.observe()
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func require(ok:bool,reason:String)->bool:
	if not ok:
		failures.append(reason);printerr("HUD_WITNESS_REJECT ",reason)
	return ok
func _camera_snapshot()->Dictionary:
	var seq:ImpactCinematic=g.impact_cinematic
	var cam:DescentCamera=g.camera
	var spec:Dictionary=g.effective_spec()
	var p:Vector3=g.tire.global_position
	var full:Dictionary=Framing.projected(cam,p,g.tire.global_basis,float(spec.radius),float(spec.width))
	var cue:Dictionary=g.camera_hud_status() if g.true_camera_hud else {}
	var legacy_cue:=""
	if g.slow_time>0.0:legacy_cue=("IMPACT CAM  /  %.1f×"%g.cinematic_factor) if style=="cinematic" else "IMPACT CAM   /   0.3×"
	var projected:=cam.unproject_position(p)
	var actual_style:String=g.hud_art.get_script().resource_path
	return {"process_frame":Engine.get_process_frames(),"physics_tick":Engine.get_physics_frames(),"relative_tick":Engine.get_physics_frames()-release_tick,"state":g.state,"active":seq.active,"tracked_id":seq.trigger_id,"elapsed":seq.elapsed,"wildlife_active":g.wildlife_orbit.active,"factor":g.cinematic_factor,"time_scale":Engine.time_scale,"slow_time":g.slow_time,"shot":int(cam.shot),"manual":int(cam.manual),"reduced_motion":cam.reduce_motion,"slow_enabled":g.slow_enabled,"paused":g.paused,"replaying":g.replaying,"surface":g.surface_name,"mode_prefix":Runtime.MODES[g.career.mode].to_upper(),"badge_label":g.camera_badge.text,"title_label":g.impact_title.text,"draw_source_badge":cue.get("badge",g.camera_badge.text),"draw_source_cue":cue.get("cue",legacy_cue),"hud_style_script":actual_style,"hud_visible":g.hud_art.is_visible_in_tree(),"camera_position":LabTrace.vec(cam.global_position),"camera_x":LabTrace.vec(cam.global_basis.x),"camera_y":LabTrace.vec(cam.global_basis.y),"camera_z":LabTrace.vec(cam.global_basis.z),"fov":cam.fov,"lens":cam.lens_snapshot(),"tire_position":LabTrace.vec(p),"tire_velocity":LabTrace.vec(g.tire.linear_velocity),"tire_spin":LabTrace.vec(g.tire.angular_velocity),"subject_full_envelope":full.full,"subject_projection":full,"subject_screen":[projected.x,projected.y],"score":g.stage_score,"hit_count":g.career_hits.hits.size(),"actual_named_hit":g.career_hits.hits.has(target_id),"game_time":g.time,"mass_kg":g.tire.mass,"manual_sent":manual_sent}
func _phase(r:Dictionary)->String:
	if r.state!="RUNNING" or r.paused or r.replaying or not r.hud_visible:return ""
	if r.active and r.tracked_id==target_id and r.actual_named_hit and r.shot==DescentCamera.Shot.HERO and r.manual==0:
		seen_actual_orbit=true
		if r.elapsed<.75 and r.factor>.7:return "enter_orbit"
		if r.elapsed>.35 and r.elapsed<2.8 and r.factor<=.34:return "slow_orbit"
		if r.elapsed>2.0 and r.factor>=.45 and r.factor<=.85:return "resume_mid"
		if r.elapsed>2.0 and r.factor>.85 and r.factor<.999:return "resume_late"
	elif not r.active and r.shot==DescentCamera.Shot.SKATE and r.manual==0:
		if not seen_actual_orbit and not r.actual_named_hit:return "ordinary_skate"
		if seen_actual_orbit and r.elapsed>=4.0 and r.factor>=.999:return "restored_skate"
	elif manual_sent and not r.active and r.manual==DescentCamera.Shot.HERO and r.shot==DescentCamera.Shot.HERO and r.factor>=.999:return "manual_hero"
	return ""
func observe()->void:
	if release_tick<0 or not is_instance_valid(g):return
	if not pending.is_empty():require(false,"Previous selected process did not produce actual same-frame postdraw");pending={}
	var r:=_camera_snapshot()
	records.append(r)
	var label:=_phase(r)
	if label.is_empty() or row_by_phase.has(label):return
	pending=r.duplicate(true);pending["phase"]=label
func _after_draw()->void:
	if pending.is_empty():return
	var r:=pending;pending={}
	var post:=_camera_snapshot()
	var before:=r.duplicate();before.erase("phase");var same:bool=post==before
	if not require(same and post.process_frame==r.process_frame and post.physics_tick==r.physics_tick,"Selected process/draw state not identical: "+str(r.phase)):return
	var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var primitives:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var im:=root.get_texture().get_image()
	if not require(im!=null and not im.is_empty() and im.get_size()==expected_size and draws>0 and primitives>0,"Actual root framebuffer missing/unrendered/wrong dimensions"):return
	var path:=output.path_join(str(r.phase)+".png")
	if not require(im.save_png(path)==OK,"Actual PNG write failed"):return
	var row:=r.duplicate(true);row["post_process_frame"]=post.process_frame;row["post_physics_tick"]=post.physics_tick;row["same_runtime_state"]=same;row["draw_calls"]=draws;row["primitives"]=primitives;row["png"]=path.get_file();row["sha256"]=FileAccess.get_sha256(path);row["size"]=[im.get_width(),im.get_height()]
	row_by_phase[r.phase]=row
	print("HUD_ACTUAL_DRAW ",JSON.stringify(row))
func _parse()->bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
		if a.begins_with("--capture-source-sha="):source_sha=a.trim_prefix("--capture-source-sha=")
		if a.begins_with("--hud-witness-style="):style=a.trim_prefix("--hud-witness-style=")
		if a.begins_with("--hud-witness-arm="):arm=a.trim_prefix("--hud-witness-arm=")
		if a.begins_with("--hud-witness-size="):
			var parts:=a.trim_prefix("--hud-witness-size=").split("x")
			if parts.size()==2:expected_size=Vector2i(parts[0].to_int(),parts[1].to_int())
		if a.begins_with("--trace="):trace_path=a.trim_prefix("--trace=")
	if DisplayServer.get_name()=="headless":printerr("HUD_WITNESS_REJECT headless cannot produce actual raster proof");return false
	if not OS.has_feature("editor") or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or RenderingServer.get_rendering_device()==null or Engine.physics_ticks_per_second!=120:return false
	var re:=RegEx.new();re.compile("^[0-9a-f]{40}$")
	if output.is_empty() or re.search(source_sha)==null or not style in ["stock","cinematic"] or not arm in ["default","positive","negative"] or not expected_size in [Vector2i(1280,720),Vector2i(1680,720),Vector2i(1024,768)] or trace_path!=output.path_join("runtime.jsonl"):return false
	var args:=OS.get_cmdline_user_args()
	for flag:String in ["--capture-mode","--capture-stage=0","--baseline-world-preview","--career-moving-props","--film-focus","--film-grade","--trace-stride=1"]:
		if not flag in args:return false
	if ("--camera-hud-true-cue" in args)!=(arm!="default") or ("--no-camera-hud-true-cue" in args)!=(arm=="negative"):return false
	if HUDMotionReview.active()!=(style=="cinematic"):return false
	for path:String in PIN:
		var actual:=FileAccess.get_sha256("res://"+path);source_hashes[path]=actual
		if actual!=PIN[path]:printerr("HUD_WITNESS_REJECT source pin mismatch ",path);return false
	return true
func _manifest()->void:
	if output.is_empty():return
	var rd:=RenderingServer.get_rendering_device()
	var doc:Dictionary={"schema":1,"source_sha":source_sha,"runtime_sha":RUNTIME_SHA,"source_sha256":source_hashes,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"device":rd.get_device_name() if rd else "","display":DisplayServer.get_name(),"style":style,"arm":arm,"actual_size":[expected_size.x,expected_size.y],"runtime_trace":"runtime.jsonl","runtime_trace_sha256":FileAccess.get_sha256(trace_path) if FileAccess.file_exists(trace_path) else "","target_id":target_id,"actual_source_swept_route":route,"staged_start_not_natural":true,"normal_game_camera_after_release":true,"no_manual_hud_refresh":true,"release_tick":release_tick,"rows":row_by_phase,"observations":records,"failures":failures,"verdict":"CAPTURED_PENDING_INDEPENDENT_PIXEL_REVIEW" if failures.is_empty() else "REJECT"}
	var file:=FileAccess.open(output.path_join("hud-raster-manifest.json"),FileAccess.WRITE)
	if file:file.store_string(JSON.stringify(doc,"\t")+"\n");file.close()
func finish(code:int)->void:
	if is_instance_valid(observer):observer.set_process(false)
	if RenderingServer.frame_post_draw.is_connected(_after_draw):RenderingServer.frame_post_draw.disconnect(_after_draw)
	if is_instance_valid(g):g.trace.close()
	_manifest();Engine.time_scale=original_scale;RenderingServer.render_loop_enabled=old_render
	quit(code)
func run()->void:
	if not _parse():quit(2);return
	if DirAccess.dir_exists_absolute(output):
		if FileAccess.file_exists(output.path_join("hud-raster-manifest.json")) or FileAccess.file_exists(trace_path):printerr("HUD_WITNESS_REJECT existing output");quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	old_render=RenderingServer.render_loop_enabled;original_scale=Engine.time_scale
	RenderingServer.render_loop_enabled=false
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false);settings.set_value("contact_shadows",false,false)
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(6)
	if not require(g.true_camera_hud==(arm=="positive") and g.hud_art.is_visible_in_tree() and (g.hud_art is CinematicHUDArt)==(style=="cinematic"),"Actual selected HUD option/style visible"):finish(3);return
	g.career.read_only=true;var p:Runtime.Progress=g.career.progress
	p.clean_stars=[3,3,3,3,3,3];p.clean_scores=[2000,3000,3500,4000,4500,5000];p.mastery_stars=[3,3,3,3,3,3]
	p.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2};p.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	if not require(g._career_set_stage(0,Runtime.Progress.Mode.MASTERY),"Actual legal career stage"):finish(3);return
	g._select_tire(11);await ticks(6)
	var chosen:=Route.choose(g)
	if not require(not chosen.is_empty(),"Actual swept authored dynamic crate route"):finish(4);return
	var target:DescentTarget=chosen.target;target_id=target.target_id;var start:Vector3=chosen.start;var heading:=deg_to_rad(float(chosen.heading_deg));var vel:Vector3=chosen.tangent*SPEED
	route={"id":target_id,"safe":chosen.safe,"unsafe":chosen.unsafe,"start":LabTrace.vec(start),"velocity":LabTrace.vec(vel),"heading":chosen.heading_deg,"tire_id":g.career.selected_id,"tire_mass_kg":g.tire.mass}
	g.aim_slider.value=chosen.heading_deg;g.power_slider.value=11;g.slow_enabled=true;g.launch();await ticks(2)
	if not require(g.state=="RUNNING" and g.stage_score==0 and g.career_hits.hits.is_empty() and g.trace.file!=null,"Actual attempt starts no phantom score/hits; real trace open"):finish(4);return
	g.tire.freeze=true;g.tire.global_position=start;g.tire.rotation=Vector3(0,-heading,0);g.last_position=start;g.last_x=start.x
	g.camera.manual=DescentCamera.Shot.DIRECTOR;g.camera.shot=DescentCamera.Shot.CHASE;g.camera.shot_age=3.0;g.camera.initialized=false;g.camera.update_camera(.016,start,vel,true,g.world)
	observer=Observer.new();observer.witness=self;observer.process_priority=100;root.add_child(observer)
	RenderingServer.frame_post_draw.connect(_after_draw)
	RenderingServer.render_loop_enabled=true
	# Freeze the tree only while getting renderer ready at declared stage pose;
	# no simulation or fake event during warmup; normal wall clock thereafter.
	paused=true;observer.set_process(false)
	for i in 3:await process_frame;await RenderingServer.frame_post_draw
	paused=false;observer.set_process(true)
	g.tire.freeze=false;g.tire.linear_velocity=vel;g.tire.angular_velocity=g.tire.global_basis.z*(-CareerLaunchProfile.launch_spin(SPEED,float(g.effective_spec().radius)))
	g.pre_contact_speed=SPEED;g.pre_contact_dir=vel.normalized();g.cinematic_clock_usec=Time.get_ticks_usec();release_tick=Engine.get_physics_frames()
	# Actual native cinematic wall clock, not a synthetic/forced frame dt.
	var started:=Time.get_ticks_usec()
	while Time.get_ticks_usec()-started<35000000 and failures.is_empty():
		await process_frame
		if row_by_phase.has("restored_skate") and not manual_sent:
			manual_sent=true
			for i in 6:
				var e:=InputEventKey.new();e.keycode=KEY_C;e.pressed=true;g._unhandled_input(e)
		if row_by_phase.has("manual_hero"):break
	for phase:String in REQUIRED:require(row_by_phase.has(phase),"Missing actual phase "+phase)
	require(g.career_hits.hits.has(target_id) and seen_actual_orbit and g.state=="RUNNING" and is_equal_approx(Engine.time_scale,1.0),"Actual named hit, live orbit complete and continuing run")
	finish(1 if not failures.is_empty() else 0)
