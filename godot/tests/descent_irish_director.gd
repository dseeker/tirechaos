extends SceneTree
# Natural roll camera sampling and explicit camera-only predictive fixtures.
# Native snapshots (optional) capture real scene without posing the tire.
var game:Node3D
var assertions:=0
var failures:=0
var capture_dir:=""
func _initialize() -> void: call_deferred("run")
func check(ok:bool,label:String) -> void:
	assertions+=1
	if not ok: failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int) -> void:
	for i in n: await physics_frame
func snap(label:String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name()=="headless":return
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	print("CAPTURE ",label," ",im.save_png(capture_dir.path_join(label+".png")))
	RenderingServer.render_loop_enabled=false
func run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):
			capture_dir=a.trim_prefix("--capture-dir=")
			DirAccess.make_dir_recursive_absolute(capture_dir)
			RenderingServer.render_loop_enabled=false
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await ticks(8)
	var cam:DescentCamera=game.camera
	check(not game.world.exposure.auto_exposure_enabled and game.world.env.tonemap_mode==Environment.TONE_MAPPER_AGX,"outdoor photometric exposure locked with filmic AgX")
	# v0.4.2 intentionally enables bounded cinema optics on native desktop,
	# but launch/aim must remain undistorted and compatibility defaults off.
	check(game.lens_effects_enabled==(not WebProfile.compatibility()),"native default optics enabled; compatibility default disabled")
	var ready_fx:Dictionary=game.lens_fx.snapshot()
	check(cam.lens.profile=="LAUNCH_WIDE" and not ready_fx.visible and ready_fx.fringe==0.0 and ready_fx.distortion==0.0 and ready_fx.flare==0.0 and ready_fx.dirt==0.0,"no gratuitous optical fringe, distortion or flare in production launch view")
	await snap("01-natural-irish-ready")
	# Explicit staged CAMERA fixture, not a physical tire impact. Use a
	# real visible game target and predict from relative horizontal motion.
	var target:DescentTarget
	for item in game.world.targets.get_children():
		if item is DescentTarget and item.kind==0:
			target=item
			break
	check(is_instance_valid(target),"real Irish target available")
	if not is_instance_valid(target):quit(1);return
	var p:=target.global_position-Vector3.RIGHT*10.0
	p.y=game.world.height(p.x,p.z)+.75
	cam.predict_interest(p,Vector3.RIGHT*10.0,game.world)
	check(cam.interest_id==target.target_id and cam.interest_score>.65,"weighted predictor selects real approaching target")
	cam.predict_interest(p,-Vector3.RIGHT*10.0,game.world)
	check(cam.interest_id!=target.target_id,"target behind tire does not trigger")
	var t0:Transform3D=game.tire.transform
	game.set_process(false)
	cam.shot=DescentCamera.Shot.CHASE
	cam.last_forward=Vector3.RIGHT
	cam.shot_age=3.0
	cam.interest_clock=0.0
	cam.gopro_cooldown=0.0
	cam.update_camera(.016,p,Vector3.RIGHT*10.0,true,game.world)
	check(cam.shot==DescentCamera.Shot.GOPRO and cam.gopro_anchored,"predicted approach switches to visible trackside mount")
	var anchor:Vector3=cam.position
	for i in 12:
		var step:=p+Vector3.RIGHT*(float(i)*.08)
		step.y=game.world.height(step.x,step.z)+.75
		cam.update_camera(.008,step,Vector3.RIGHT*10.0,true,game.world)
	check(cam.position.distance_to(anchor)<.001,"GoPro pans from stationary terrain mount")
	check(game.tire.transform.is_equal_approx(t0),"camera prediction/placement never writes tire state")
	game.set_process(true)
	game.prepare()
	await ticks(6)
	game.power_slider.value=8.0
	game.launch()
	var framed:=0
	var frames:=0
	var max_ev_error:=0.0
	var captured:=false
	var optics_bounded:=true
	for i in 1300:
		await ticks(1)
		if game.state!="RUNNING":break
		if i<10:continue
		frames+=1
		if cam.is_position_in_frustum(game.tire.global_position): framed+=1
		var l:Dictionary=cam.lens_snapshot()
		max_ev_error=maxf(max_ev_error,absf(l.ev100-l.stage_ev100))
		var fx:Dictionary=game.lens_fx.snapshot()
		optics_bounded=optics_bounded and absf(float(fx.distortion))<=.016001 and float(fx.fringe)>=0.0 and float(fx.fringe)<=.002001 and float(fx.flare)>=0.0 and float(fx.flare)<=1.000001 and float(fx.dirt)>=0.0 and float(fx.dirt)<=.045001
		if DisplayServer.get_name()=="headless" or WebProfile.compatibility():
			optics_bounded=optics_bounded and not bool(fx.visible) and float(fx.distortion)==0.0 and float(fx.fringe)==0.0 and float(fx.flare)==0.0 and float(fx.dirt)==0.0
		if i>=180 and not captured and cam.shot==DescentCamera.Shot.CHASE:
			# Actual game pose. Comparison reconstructs the previous game's
			# chase composition at exactly this state, then restores new shot.
			var actual:Transform3D=cam.transform
			var old_focal:Vector3=cam.focal
			var pos:Vector3=game.tire.global_position
			var v:Vector3=game.tire.linear_velocity
			var f:Vector3=cam.last_forward
			var side:=f.cross(Vector3.UP)
			var focus:=pos+f*clampf(1.15+v.length()*.083,1.5,3.8)+Vector3.UP*clampf(v.y*.06,-1.7,.5)
			var dest:=focus-f*(4.8+minf(4.0,v.length()*.13))+Vector3.UP*(2.7+minf(1.2,v.length()*.04))+side*1.55
			dest.y=maxf(dest.y,game.world.height(dest.x,dest.z)+.85)
			var normalized:Vector2=cam.unproject_position(pos)/root.get_visible_rect().size
			print("NATURAL CHASE NEW pos=",actual.origin," screen=",normalized)
			paused=true
			await snap("02-natural-chase-new")
			cam.position=dest
			cam.look_at(focus)
			print("SAME-POSE BASELINE reconstructed pos=",dest," screen=",cam.unproject_position(pos)/root.get_visible_rect().size)
			await snap("03-same-run-baseline-chase-reconstructed")
			cam.transform=actual
			cam.focal=old_focal
			paused=false
			captured=true
	print("NATURAL RUN frames=",frames," framed=",framed," max_ev_error=",max_ev_error)
	check(frames>100 and framed>frames*.94,"natural release retains tire in real camera frustum")
	check(max_ev_error<.0002,"no exposure jump across real camera cuts")
	check(optics_bounded,"natural run optical response remains bounded and headless or compatibility default stays clean")
	# Replay sample restores named shot and physical lens alongside exact pose.
	game._record_sample()
	var last:Dictionary=game.replay_samples.back()
	cam.shot=DescentCamera.Shot.OVERHEAD
	game._apply_frame(last)
	check(cam.shot==last.shot and cam.transform.is_equal_approx(last.camera),"replay restores actual camera and shot label")
	check(absf(cam.lens.focal_mm-last.lens.focal_mm)<.001,"replay restores physical lens")
	print("IRISH DIRECTOR assertions=",assertions," failures=",failures)
	quit(0 if failures==0 else 1)
