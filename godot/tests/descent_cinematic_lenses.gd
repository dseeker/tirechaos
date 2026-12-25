extends SceneTree
# Actual lens state from the playable Descent scene, with natural-ready
# framing and explicitly staged real water/wildlife physics contacts.
var game: Node3D
var assertions:=0
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok:bool,label:String) -> void:
	assertions+=1
	if not ok: failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int) -> void:
	for i in n: await physics_frame
func check_optics(label:String) -> void:
	var l:Dictionary=game.camera.lens_snapshot()
	var measured:CameraAttributesPhysical=game.world.exposure
	check(absf(l.focal_mm-measured.frustum_focal_length)<.001 and absf(l.aperture_f-measured.exposure_aperture)<.001,label+" actual physical camera attributes")
	check(absf(game.camera.fov-measured.get_fov())<.005 and absf(game.camera.fov-CinematicLens.fov_for_mm(l.focal_mm))<.005,label+" physical focal length agrees with actual vertical FOV")
	check(absf(l.ev100-l.stage_ev100)<.0002,label+" stage EV unchanged despite aperture")
	check(absf(l.focus_m-measured.frustum_focus_distance)<.001 and l.focus_m>0,label+" actual physical focus distance")
func run() -> void:
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await ticks(8)
	var l:Dictionary=game.camera.lens_snapshot()
	check(l.profile=="LAUNCH_WIDE" and l.deep and absf(l.focal_mm-24.0)<.1,"launch uses genuine 24 mm wide lens")
	check(absf(l.focus_m-l.hyperfocal_m)<.08 and l.estimated_dof_far_m<0.0,"deep focus set to calculated hyperfocal distance with far limit infinity")
	check(game.camera.is_position_in_frustum(game.tire.position),"wide launch retains player tire")
	check_optics("LAUNCH")
	var stage_ev:float=l.stage_ev100
	var settings:=root.get_node_or_null("PlayerSettings")
	if settings!=null:
		settings.set_value("lens_strength",0.0,false)
		settings.set_value("reduce_motion",true,false)
		await ticks(3)
		check(game.camera.reduce_motion and game.camera.lens_effect_strength==0.0,"actual settings propagate to cinematic director")
		game.camera.apply_cinematic_lens(.12,game.world,65.0,2.4,game.tire.position,false,"SETTINGS_DETAIL",true)
		check(is_equal_approx(game.camera.lens.aperture,9.0),"settings reduce physical optical bokeh")
		settings.set_value("lens_strength",1.0,false)
		settings.set_value("reduce_motion",false,false)
		await ticks(3)
		check(not game.camera.reduce_motion and game.camera.lens_effect_strength==1.0,"cinematic settings restore camera effects")
	check(game.lens_fx.layer==0 and game.lens_fx.rect.mouse_filter==Control.MOUSE_FILTER_IGNORE,"optional lens pass stays below HUD and doesn't intercept controls")
	# Camera-only view changes don't alter tire physics.
	game.camera.manual=DescentCamera.Shot.DRONE
	game.camera.shot_age=99
	await ticks(110)
	l=game.camera.lens_snapshot()
	check(l.profile=="DRONE_WIDE" and l.deep and l.focal_mm>=24 and l.focal_mm<=35,"aerial director retains 24–35 mm landscape optics")
	check(absf(l.stage_ev100-stage_ev)<.00001,"retry/view changes do not rebase stage exposure")
	check_optics("DRONE")
	# Accessibility settings are optional: reducing lens strength narrows
	# aperture physically, preserving calibrated exposure, not just hiding CA.
	game.camera.lens_effect_strength=0.0
	game.camera.apply_cinematic_lens(.12,game.world,65.0,2.4,game.tire.position,false,"ACCESSIBILITY_DETAIL",true)
	l=game.camera.lens_snapshot()
	check(absf(l.aperture_f-9.0)<.01 and absf(l.ev100-l.stage_ev100)<.0002,"zero lens strength reduces bokeh while preserving exposure")
	game.camera.lens_effect_strength=1.0
	game.camera.manual=0
	# Actual local water collision. The tire's travel and contact flags are
	# unmodified after the initial physical position/velocity setup.
	game.practice_mode=true
	game.load_stage(4,true)
	await ticks(3)
	game.power_slider.value=8
	game.launch()
	await ticks(2)
	game.tire.position=Vector3(137.0,game.world.water_surface_at(137,0)+.75,0)
	game.tire.linear_velocity=Vector3(14,-2,0)
	game.tire.angular_velocity=Vector3(0,0,-28)
	game.camera.initialized=false
	for i in 180:
		await ticks(1)
		if game.water_skips>0: break
	check(game.water_skips>0,"actual water entry triggers a skip")
	var focal_start:float=game.camera.lens.focal_mm
	await ticks(45)
	l=game.camera.lens_snapshot()
	check(l.profile=="WATER_DETAIL" and not l.deep and l.target_focal_mm>=50 and l.target_focal_mm<=80,"water impact selects tele/detail optics")
	check(l.focal_mm>45.0 and l.focal_mm>focal_start+5.0 and l.aperture_f<3.6,"real-time focal/aperture ease into shallow depth during slow motion")
	check(absf(l.focus_m-l.target_focus_m)<maxf(.75,l.target_focus_m*.20),"water focus racks toward moving tire/spray")
	check(game.camera.is_position_in_frustum(game.tire.position),"detail water lens keeps tire in view")
	check_optics("WATER")
	# Real animal collider contact as in the coupled momentum QA.
	game.load_stage(0,true)
	game._select_tire(1)
	await ticks(6)
	var cow:DescentTarget
	for animal in game.world.wildlife:
		if animal.kind==3:
			cow=animal
			break
	check(is_instance_valid(cow),"cow target exists in game")
	if not is_instance_valid(cow):quit(1);return
	game.power_slider.value=8
	game.launch()
	await ticks(3)
	var pos:Vector3=cow.global_position-Vector3.RIGHT*2.7
	pos.y=game.world.height(pos.x,pos.z)+.89
	game.tire.global_position=pos
	game.tire.linear_velocity=Vector3.RIGHT*14.0
	game.tire.angular_velocity=Vector3(0,0,-17.5)
	for i in 80:
		await ticks(1)
		if cow.broken:break
	check(cow.broken and game.wildlife_orbit.active,"actual cow collision activates four-second orbit")
	var steady_frames:=0
	var focused_frames:=0
	var framed_frames:=0
	var pair_frames:=0
	var pair_framed:=0
	var lens_error:=0.0
	var highest_lens:=0.0
	var observed_ev_error:=0.0
	var orbit_elapsed:=0.0
	for i in 650:
		await ticks(1)
		if not game.wildlife_orbit.active:break
		l=game.camera.lens_snapshot()
		orbit_elapsed=game.wildlife_orbit.elapsed
		highest_lens=maxf(highest_lens,float(l.focal_mm))
		observed_ev_error=maxf(observed_ev_error,absf(float(l.ev100)-float(l.stage_ev100)))
		if orbit_elapsed>.55 and orbit_elapsed<3.9:
			steady_frames+=1
			var live:Vector3=cow.ragdoll.center_world() if is_instance_valid(cow.ragdoll) else cow.global_position
			var subject:=live.lerp(game.tire.position,smoothstep(.71,1.0,orbit_elapsed/4.0)*.92)
			if game.camera.is_position_in_frustum(subject): framed_frames+=1
			if game.tire.position.distance_to(live)<4.0 and orbit_elapsed<2.8:
				pair_frames+=1
				if game.camera.is_position_in_frustum(live) and game.camera.is_position_in_frustum(game.tire.position): pair_framed+=1
			var error:=absf(float(l.focus_m)-float(l.target_focus_m))/maxf(.25,float(l.target_focus_m))
			lens_error=maxf(lens_error,error)
			if l.profile=="WILDLIFE_ORBIT_DETAIL" and l.focal_mm>=49.0 and l.focal_mm<=80.0 and l.aperture_f<3.3 and error<.28: focused_frames+=1
	print("ORBIT DETAIL steady ",steady_frames," focused ",focused_frames," framed ",framed_frames," pair ",pair_framed,"/",pair_frames," max mm ",highest_lens," max rel focus error ",lens_error," EV error ",observed_ev_error)
	check(steady_frames>200 and focused_frames>=steady_frames*.92,"50–80 mm real-time orbit detail lens tracks moving subject")
	check(framed_frames>=steady_frames*.96,"tracked orbit subject remains framed")
	check(pair_frames==0 or pair_framed>=pair_frames*.90,"nearby tire and animal remain together in the impact composition")
	check(observed_ev_error<.0002,"no exposure jump during moving four-second orbit")
	check(not game.wildlife_orbit.active and is_equal_approx(game.wildlife_orbit.elapsed,4.0),"lens transitions do not alter four-second real orbit clock")
	check(game.camera.shot==DescentCamera.Shot.CHASE and is_equal_approx(Engine.time_scale,1.0),"orbit returns to normal-time chase")
	await ticks(100)
	l=game.camera.lens_snapshot()
	check(l.deep and l.focal_mm>=24.0 and l.focal_mm<=35.0 and l.aperture_f>7.5,"post-impact rack eases back to wide deep focus")
	check_optics("POST IMPACT")
	# The earlier bounded fixture used a shorter gameplay timer. A freely
	# rolling tire can take longer to settle or physically leave the map.
	# This is a QA observation budget, not an actual run endpoint.
	for i in 28800:
		if game.state=="RESULTS":break
		await ticks(1)
	check(game.state=="RESULTS","actual wildlife run genuinely settles or exits playable mountain")
	if game.state!="RESULTS":
		print("CINEMATIC LENS QA %d assertions, %d failures"%[assertions,failures])
		quit(1);return
	var score:int=game.stage_score
	game.start_replay()
	var replay_frame:Dictionary={}
	for sample in game.replay_samples:
		if sample.has("lens") and sample.lens.profile=="WILDLIFE_ORBIT_DETAIL" and float(sample.lens.focal_mm)>50.0:
			replay_frame=sample
			break
	check(not replay_frame.is_empty(),"impact replay contains physical lens sample")
	if not replay_frame.is_empty():
		game._apply_frame(replay_frame)
		l=game.camera.lens_snapshot()
		check(absf(l.focal_mm-replay_frame.lens.focal_mm)<.001 and absf(l.focus_m-replay_frame.lens.focus_m)<.001 and absf(l.aperture_f-replay_frame.lens.aperture_f)<.001,"replay restores measured focal length, focus and aperture")
	game._play_replay(999.0)
	check(game.stage_score==score and not game.replaying,"lens replay does not change score or run")
	print("CINEMATIC LENS QA %d assertions, %d failures"%[assertions,failures])
	quit(1 if failures>0 else 0)
