extends SceneTree
## Actual Godot CameraAttributesPhysical projection over all 15 reference
## stock envelopes. Headless checks do NOT prove rendered bokeh or GPU FPS.
const Fit=preload("res://scripts/impact_framing.gd")
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func camera_pose(camera:Camera3D,radius:float,close:bool)->void:
	var distance:=maxf(2.4,radius*7.0) if close else maxf(7.5,radius*17.0)
	var elevation:=deg_to_rad(13.0 if close else 46.0)
	camera.global_position=Vector3(distance*cos(elevation),distance*sin(elevation),0.0)
	camera.look_at(Vector3.ZERO)
func attributes()->CameraAttributesPhysical:
	var p:=CameraAttributesPhysical.new();p.exposure_aperture=8.0;p.exposure_shutter_speed=500.0;p.exposure_sensitivity=100.0;p.frustum_near=.05;p.frustum_far=12000.0;return p
func run()->void:
	var camera:=Camera3D.new();root.add_child(camera);camera.make_current()
	await process_frame
	var args:=OS.get_cmdline_user_args()
	var expected:=FormationOpticPolicy.FLAG in args and not FormationOpticPolicy.OFF_FLAG in args
	check(FormationOpticPolicy.requested(false,1.0)==expected,"positive flag and explicit negative precedence")
	check(not FormationOpticPolicy.requested(true,1.0) and not FormationOpticPolicy.requested(false,0.0),"reduced motion and zero optical strength disable choreography")
	var profiles:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/career_tires/reference_profiles.json"))
	check(profiles.tires.size()==15,"actual fifteen source tire profiles")
	var wide_parity:=true
	var native_portrait:=RenderingServer.get_current_rendering_method()=="forward_plus" and not OS.has_feature("web")
	for i in 1021:
		var elapsed:=float(i)/120.0
		var angle:=13.0+27.0*(.5-.5*cos(elapsed*TAU/8.5))
		var plan:=FormationOpticPolicy.intent(elapsed,angle,1.0,native_portrait)
		if float(plan.detail)<=.60 or not native_portrait:
			wide_parity=wide_parity and absf(float(plan.mm)-lerpf(28.0,50.0,float(plan.detail)))<.000001 and absf(float(plan.aperture)-lerpf(9.0,3.5,float(plan.detail)))<.000001
	check(wide_parity,"exact prior wide and intermediate Formation optical intent")
	for spec in profiles.tires:
		var radius:float=spec.radius;var width:float=spec.width
		var physical:=attributes();camera.attributes=physical
		var lens:=CinematicLens.new()
		camera_pose(camera,radius,true);var fixed_eye:=camera.global_position
		var close:=FormationOpticPolicy.apply(camera,lens,physical,Vector3.ZERO,radius,0.0,13.0,1.0,1.0/120.0,true)
		var projected:=Fit.projected(camera,Vector3.ZERO,Basis.IDENTITY,radius,width)
		var close_fov:=camera.fov
		check(close.active and close.conservative_frame_safe and projected.full and camera.global_position==fixed_eye and lens.focal_mm>28.0 and lens.focal_mm<=(75.0 if native_portrait else 50.0),"close whole-tire physical lens and unchanged eye "+str(spec.id))
		check(absf(lens.aperture-(2.8 if native_portrait else 3.5))<.001 and absf(lens.focus_m-camera.global_position.length())<.01 and absf(lens.ev100_equivalent()-lens.snapshot().stage_ev100)<.0002,"close real aperture, subject focus, invariant exposure "+str(spec.id))
		print("OPTIC_CLOSE ",spec.id," mm=",lens.focal_mm," fov=",close_fov," cap=",close.geometric_cap_mm," projected=",projected.bounds)
		camera_pose(camera,radius,false);fixed_eye=camera.global_position
		var wide:=FormationOpticPolicy.apply(camera,lens,physical,Vector3.ZERO,radius,4.25,46.0,1.0,1.0/120.0,true)
		projected=Fit.projected(camera,Vector3.ZERO,Basis.IDENTITY,radius,width)
		check(wide.wide and wide.conservative_frame_safe and projected.full and camera.global_position==fixed_eye and absf(lens.focal_mm-28.0)<.001 and absf(lens.aperture-9.0)<.001 and camera.fov>close_fov,"wide true full-tire scenic reveal, no eye shift "+str(spec.id))
		check(lens.snapshot().estimated_dof_far_m<0.0 and absf(lens.ev100_equivalent()-lens.snapshot().stage_ev100)<.0002,"wide hyperfocal infinity estimate, invariant EV "+str(spec.id))
	var p:=attributes();camera.attributes=p;var lens:=CinematicLens.new();camera_pose(camera,.2075,true)
	var eye:=camera.global_position;var maximum:=0.0;var minimum:=80.0;var max_step:=0.0;var max_ev:=0.0;var safe_count:=0;var prev:=75.0;var min_f:=16.0;var max_f:=0.0
	for i in 1021:
		var t:=float(i)/120.0;var elevation:=13.0+27.0*(.5-.5*cos(t*TAU/8.5))
		var s:=FormationOpticPolicy.apply(camera,lens,p,Vector3.ZERO,.2075,t,elevation,1.0,1.0/120.0,i==0)
		maximum=maxf(maximum,lens.focal_mm);minimum=minf(minimum,lens.focal_mm)
		# The initial explicit snap accepts the actual geometric cap; only
		# subsequent continuous frames are the eased-transition contract.
		if i>0:max_step=maxf(max_step,absf(lens.focal_mm-prev))
		prev=lens.focal_mm
		min_f=minf(min_f,lens.aperture);max_f=maxf(max_f,lens.aperture);max_ev=maxf(max_ev,absf(lens.ev100_equivalent()-lens.snapshot().stage_ev100))
		if s.conservative_frame_safe and camera.global_position==eye:safe_count+=1
	print("OPTIC_CYCLE actual mm=",minimum,"..",maximum," f=",min_f,"..",max_f," step_mm=",max_step," EV_error=",max_ev," safe=",safe_count," renderer=",RenderingServer.get_current_rendering_method())
	check(minimum<28.1 and maximum>(60.0 if native_portrait else 49.0) and max_step<(.6 if native_portrait else .4) and min_f<(2.9 if native_portrait else 3.6) and max_f>8.9 and max_ev<.0002 and safe_count==1021,"smooth physical zoom/f-stop cycle with actual projection and invariant framing/EV")
	print("FORMATION OPTICS QA ",checks," assertions, ",failures," failures")
	quit(0 if failures==0 else 1)
