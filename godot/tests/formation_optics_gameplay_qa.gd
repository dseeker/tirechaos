extends SceneTree
## Actual next-generation Irish scene, public-equivalent Space/C inputs.
## No body transforms, velocities, scores, or unlocked career records written.
## Compare true solver/score witnesses; headless FOV is not visible DOF proof.
const Fit=preload("res://scripts/impact_framing.gd")
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func press(g:Node,key:Key)->void:
	var input:=InputEventKey.new();input.pressed=true;input.keycode=key;g._unhandled_input(input)
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func body_sample(g:Node)->Array:
	return [LabTrace.vec(g.tire.global_position),LabTrace.vec(g.tire.linear_velocity),LabTrace.vec(g.tire.angular_velocity),g.stage_score,g.impact_count,g.state,Engine.time_scale]
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var reduced:bool="--qa-force-reduce-motion" in args
	if reduced:
		var settings:=root.get_node("PlayerSettings")
		settings.values["reduce_motion"]=true
	var expected:bool=FormationOpticPolicy.FLAG in args and not FormationOpticPolicy.OFF_FLAG in args and not reduced
	var g:Node=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	await ticks(10);g.career.read_only=true
	var witness:Array=[];var ready_optical:bool=true
	for i in 30:
		await physics_frame;witness.append(body_sample(g));ready_optical=ready_optical and not g.camera.lens_snapshot().has("formation_optics") and absf(g.camera.lens.focal_mm-24.0)<.01
	check(ready_optical,"default READY physical lens remains 24mm, no formation optics")
	press(g,KEY_SPACE);await ticks(12);press(g,KEY_C);press(g,KEY_C)
	var initial:Vector3=g.tire.global_position
	var spec:Dictionary=g.effective_spec();var finite_count:=0;var framed:=0;var active_count:=0;var safe_count:=0;var rejects:=0
	var max_mm:=0.0;var min_mm:=80.0;var min_f:=16.0;var max_f:=0.0;var max_ev:=0.0
	for i in 1020:
		await physics_frame;witness.append(body_sample(g))
		var lens:Dictionary=g.camera.lens_snapshot()
		if g.camera.global_position.is_finite():finite_count+=1
		var world_bounds:=Fit.projected(g.camera,g.tire.global_position,g.tire.global_basis,float(spec.radius),float(spec.width))
		if world_bounds.full:framed+=1
		if lens.has("formation_optics"):
			active_count+=1
			if bool(lens.formation_optics.conservative_frame_safe):safe_count+=1
		if g.camera.formation.snapshot().get("camera_safety_rejected",false):rejects+=1
		max_mm=maxf(max_mm,float(lens.focal_mm));min_mm=minf(min_mm,float(lens.focal_mm));min_f=minf(min_f,float(lens.aperture_f));max_f=maxf(max_f,float(lens.aperture_f));max_ev=maxf(max_ev,absf(float(lens.ev100)-float(lens.stage_ev100)))
	var distance:float=g.tire.global_position.distance_to(initial)
	check(g.camera.manual==DescentCamera.Shot.FORMATION and finite_count==1020 and distance>20.0 and rejects==0,"actual public-equivalent launch/C formation real physical motion")
	check(framed>=1010,"actual oriented complete tire inside viewport safe envelope while moving")
	if expected:
		check(active_count==1020 and safe_count==1020 and max_mm>43.0 and min_mm<29.0 and min_f<5.5 and max_f>8.5 and max_ev<.0002,"actual optional wide/close lens cycle, subject envelope, invariant stage exposure")
	else:
		check(active_count==0 and max_mm<28.01,"disabled/reduced/negative keeps actual original 28mm Formation lens")
	print("FORMATION_GAMEPLAY_WITNESS ",JSON.stringify(witness).sha256_text()," expected=",expected," reduced=",reduced," distance=",distance," actual_mm=",min_mm,"..",max_mm," f=",min_f,"..",max_f," active=",active_count," safe=",safe_count," framed=",framed," finite=",finite_count," score=",g.stage_score," hits=",g.impact_count," EV_error=",max_ev)
	print("FORMATION GAMEPLAY OPTICS QA ",checks," assertions, ",failures," failures")
	g.queue_free();await ticks(3);quit(0 if failures==0 else 1)
