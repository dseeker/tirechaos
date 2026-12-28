extends SceneTree
# Actual camera projection/physical resources, actual normal legal Bowling/Curling launch, no raster claims.
const Optics=preload("res://scripts/trial_formation_optics.gd")
const Fit=preload("res://scripts/impact_framing.gd")
var checks:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func _press(g:TireTrials,keycode:Key)->void:
	var e:=InputEventKey.new();e.keycode=keycode;e.pressed=true;g._unhandled_key_input(e)
func _fixture(native:bool)->void:
	var cam:=Camera3D.new();root.add_child(cam);cam.fov=65;cam.current=true
	var body:=RigidBody3D.new();body.freeze=true;root.add_child(body);body.position=Vector3(0,1.1,0);body.rotation=Vector3(.3,1.2,.15)
	var shape:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=.838;cylinder.height=1.092;shape.shape=cylinder;body.add_child(shape)
	cam.position=Vector3(4.,2.,5.);cam.look_at(body.position)
	var source:=CameraAttributesPhysical.new();source.exposure_aperture=5.6;source.exposure_shutter_speed=200.;source.exposure_sensitivity=200.
	var initial_pose:=cam.transform;var original_shape:=body.transform;var o:=Optics.new();var before_fov:=cam.fov
	for i in 50:o.step(cam,source,native,body.position,.838,1.092,0.,13.,1.,.04)
	check(o.active and o.focal_mm>38. and o.focal_mm<=50.001 and cam.fov<before_fov,"real near lens narrows default 65° in "+str(native))
	check(Fit.projected(cam,body.position,body.global_basis,.838,1.092).full,"actual whole oriented tire envelope remains in-frame")
	check(cam.transform==initial_pose and body.transform==original_shape,"eye pose and physical body transform untouched")
	check((is_instance_valid(cam.attributes) and cam.attributes!=source and absf(o.aperture*o.aperture*o.physical.exposure_shutter_speed-source.exposure_aperture*source.exposure_aperture*source.exposure_shutter_speed)<.05 and absf(o.focus_m-maxf(.25,-cam.to_local(body.position).z))<.02) if native else (cam.attributes==null and o.last.aperture_f==0. and o.last.focus_m==0.),"native resource exposure/focus or compatibility FOV only")
	check(is_equal_approx(source.exposure_aperture,5.6) and is_equal_approx(source.exposure_shutter_speed,200.),"original authored environment attributes unchanged")
	for i in 50:o.step(cam,source,native,body.position,.838,1.092,4.25,50.,1.,.04)
	check(o.focal_mm<20. and cam.fov>60.,"wide reveal eases back to actual broad lens")
	o.restore();check(cam.attributes==null and is_equal_approx(cam.fov,65.),"restore exact baseline projection and resource")
	cam.position=Vector3(0.,1.1,1.0);cam.look_at(body.position);o.step(cam,source,native,body.position,.838,1.092,0.,13.,1.,.04)
	check(not o.active and cam.attributes==null and is_equal_approx(cam.fov,65.),"unsafe close physical envelope does not narrow or reposition")
	cam.queue_free();body.queue_free();await ticks(2)
func _live(path:String,power:float,enable:bool)->void:
	var g:Node3D=load(path).instantiate();root.add_child(g);await ticks(4)
	# Normally headless does not allocate visual pass; explicit fixture adapter
	# uses the real production class without pretending a renderer is active.
	if not is_instance_valid(g.lens_fx):
		g.lens_fx=CinematicLensFX.new();g.add_child(g.lens_fx);g.lens_fx.allowed=true
	var settings:=root.get_node("PlayerSettings");settings.set_value("quality",2,false);settings.set_value("reduce_motion",false,false);settings.set_value("lens_strength",1.,false)
	check(g.state==TireTrials.State.AIM and is_equal_approx(g.camera.fov,65.),"actual aim remains 65°")
	_press(g,KEY_C);check(g.drone_enabled and g.camera_choice==1,"actual public C selected manual Formation")
	g.power_slider.value=power;g.angle_slider.value=0.;g.offset_slider.value=0.;check(g.launch(),"actual legal launch")
	var rows:Array=[];var pose:Array=[];var active_count:=0;var min_fov:=65.;var ever_native:=false
	for i in 140:
		await physics_frame
		if not is_instance_valid(g.active_tire):break
		rows.append([LabTrace.vec(g.active_tire.global_position),LabTrace.vec(g.active_tire.linear_velocity),LabTrace.vec(g.active_tire.angular_velocity),g.bowling_score,g.curling_score.duplicate(),g.shot_clock])
		pose.append([LabTrace.vec(g.camera.global_position),LabTrace.vec(g.camera.global_basis.z)])
		var opt:Variant=g.get("formation_optics")
		if opt!=null and opt.active:
			active_count+=1;min_fov=minf(min_fov,g.camera.fov);ever_native=ever_native or is_instance_valid(g.camera.attributes)
	check((active_count>=30 and min_fov<63.) if enable else active_count==0,"actual rolling Formation optics activate only explicit candidate")
	_press(g,KEY_L);await ticks(2)
	var opt:Variant=g.get("formation_optics")
	check((opt==null or not opt.active) and g.drone_enabled and is_equal_approx(g.camera.fov,65.),"actual L-off restores baseline in ongoing Formation")
	_press(g,KEY_L);await ticks(2)
	_press(g,KEY_C);await ticks(4)
	opt=g.get("formation_optics")
	check((opt==null or not opt.active) and g.camera.attributes==null and is_equal_approx(g.camera.fov,65.),"actual C exit immediately restores ordinary 65° chase")
	# Continue actual physics to natural score; no injected collisions, result or position.
	for i in 2500:
		await physics_frame
		if g.state==TireTrials.State.RESULT:break
	check(g.state==TireTrials.State.RESULT,"actual legal run physically settles")
	print("TRIAL_OPTIC_PHYS ",JSON.stringify({"mode":g.mode,"rows":rows,"result":g.last_result}))
	print("TRIAL_OPTIC_POSE ",JSON.stringify({"mode":g.mode,"rows":pose}))
	print("TRIAL_OPTIC_ACTIVE ",JSON.stringify({"mode":g.mode,"frames":active_count,"min_fov":min_fov,"native_resource_bound":ever_native,"renderer":RenderingServer.get_current_rendering_method()}))
	root.remove_child(g);g.queue_free();await ticks(3)
func run()->void:
	var enabled:=Optics.requested(OS.get_cmdline_user_args())
	check(not Optics.requested(PackedStringArray()) and Optics.requested(PackedStringArray([Optics.FLAG])) and not Optics.requested(PackedStringArray([Optics.FLAG,Optics.NEGATIVE])),"explicit negative is authoritative")
	check(not Optics.eligible(true,false,2,1.,false,true,true) and not Optics.eligible(true,true,1,1.,false,true,true) and not Optics.eligible(true,true,2,0.,false,true,true) and not Optics.eligible(true,true,2,1.,true,true,true) and not Optics.eligible(true,true,2,1.,false,false,true),"L, quality, strength, comfort and aiming gates")
	await _fixture(true);await _fixture(false)
	await _live("res://scenes/tire_bowling.tscn",12.,enabled)
	await _live("res://scenes/tire_curling.tscn",7.25,enabled)
	print("TRIAL FORMATION OPTICS QA ",checks," checks, ",failed," failures active=",enabled)
	quit(int(failed>0))
