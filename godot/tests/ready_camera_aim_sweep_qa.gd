extends SceneTree
# Actual READY UI aim input, no camera or tire transform injection.
# Real fixed-scale child and ultra mining tires; independent sphere/arc
# and full oriented outer-cylinder projection checks each display frame.
const Runtime=preload("res://scripts/career_runtime.gd")
const DT:=1.0/120.0
var g:Node3D
var checks:=0
var failures:=0
var probe:=SphereShape3D.new()
var previous_eye:=Vector3.ZERO
var previous_angle:=0.0
var previous_rate:=0.0
var result:Dictionary={}
var output:=""
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await process_frame
func sphere(p:Vector3,motion:Vector3=Vector3.ZERO)->PhysicsShapeQueryParameters3D:
	probe.radius=.16
	var q:=PhysicsShapeQueryParameters3D.new();q.shape=probe;q.transform=Transform3D(Basis.IDENTITY,p);q.motion=motion;q.collision_mask=15;q.exclude=[g.tire.get_rid()]
	return q
func envelope_margin()->float:
	var viewport:=g.get_viewport().get_visible_rect().size
	var s:Dictionary=g.effective_spec()
	var margin:=1.0
	for i in 36:
		var theta:=TAU*float(i)/36.0
		for z in [-.5,.5]:
			var p:Vector3=g.tire.global_transform*Vector3(cos(theta)*float(s.radius),sin(theta)*float(s.radius),z*float(s.width))
			if g.camera.is_position_behind(p):return -1.0
			var uv:Vector2=g.camera.unproject_position(p)/viewport
			margin=minf(margin,minf(minf(uv.x,1.0-uv.x),minf(uv.y,1.0-uv.y)))
	return margin
func reset_metrics()->void:
	previous_eye=g.camera.global_position
	var subject:Vector3=g.tire.global_position
	var offset:=previous_eye-subject
	previous_angle=atan2(offset.z,offset.x);previous_rate=0.0
	result={"frames":0,"max_step_m":0.0,"max_angle_deg":0.0,"max_accel_deg_s2":0.0,"max_input_error_deg":0.0,"max_eye_error_m":0.0,"max_range_error_m":0.0,"max_focal_error_mm":0.0,"sphere_overlaps":0,"swept_collisions":0,"min_margin_uv":1.0}
func sample(expected:float)->void:
	await process_frame
	var eye:Vector3=g.camera.global_position
	var subject:Vector3=g.tire.global_position
	var offset:=eye-subject
	var angle:=atan2(offset.z,offset.x)
	var delta:=wrapf(angle-previous_angle,-PI,PI)
	var rate:=delta/DT
	var space:PhysicsDirectSpaceState3D=g.camera.get_world_3d().direct_space_state
	var overlap:=not space.intersect_shape(sphere(eye),1).is_empty()
	var blocked:=false
	if eye.distance_to(previous_eye)>.002:
		var swept:=space.cast_motion(sphere(previous_eye,eye-previous_eye))
		blocked=swept.size()>=2 and swept[0]<.999
	result.frames+=1
	result.max_step_m=maxf(result.max_step_m,eye.distance_to(previous_eye))
	result.max_angle_deg=maxf(result.max_angle_deg,rad_to_deg(absf(delta)))
	result.max_accel_deg_s2=maxf(result.max_accel_deg_s2,rad_to_deg(absf(rate-previous_rate))/DT)
	result.max_input_error_deg=maxf(result.max_input_error_deg,absf(rad_to_deg(float(g.aim))-expected))
	result.max_eye_error_m=maxf(result.max_eye_error_m,absf(eye.y-GroundEyeCamera.height(g.world,eye)-GroundEyeCamera.EYE_M))
	result.max_range_error_m=maxf(result.max_range_error_m,absf(Vector2(offset.x,offset.z).length()-GroundEyeCamera.DISTANCE_M))
	result.max_focal_error_mm=maxf(result.max_focal_error_mm,absf(g.camera.lens.focal_mm-GroundEyeCamera.FOCAL_MM))
	result.sphere_overlaps+=int(overlap);result.swept_collisions+=int(blocked)
	result.min_margin_uv=minf(result.min_margin_uv,envelope_margin())
	previous_eye=eye;previous_angle=angle;previous_rate=rate
func sweep(index:int,increment:int,frames_per_input:int,label:String)->void:
	g.aim_slider.value=0.0;await ticks(80)
	reset_metrics()
	var headings:Array[int]=[]
	for a in range(0,-71,-increment):headings.append(a)
	if headings.back()!=-70:headings.append(-70)
	for a in range(-70+increment,71,increment):headings.append(a)
	if headings.back()!=70:headings.append(70)
	for a in range(70-increment,-1,-increment):headings.append(a)
	if headings.back()!=0:headings.append(0)
	for a in headings:
		g.aim_slider.value=float(a)
		for frame in frames_per_input:await sample(float(a))
	for frame in 80:await sample(0.0)
	print("READY SMOOTH SWEEP ",JSON.stringify({"id":Runtime.Progress.TIRE_IDS[index],"label":label,"actual":result}))
	check(result.max_step_m<=.45 and result.max_angle_deg<=3.2 and result.max_accel_deg_s2<=8200.0,label+" bounded actual frame motion and angular acceleration")
	check(result.max_input_error_deg<.01,label+" actual player aim responds without camera lag")
	check(result.max_eye_error_m<.025 and result.max_range_error_m<.025 and result.max_focal_error_mm<.01,label+" actual fixed eye/range/focal maintained")
	check(result.sphere_overlaps==0 and result.swept_collisions==0 and result.min_margin_uv>=.02,label+" actual camera sphere, swept terrain/objects and whole tire clear")
func configure()->void:
	g.career.read_only=true
	var progress:Runtime.Progress=g.career.progress
	progress.clean_stars=[3,3,3,3,3,3];progress.mastery_stars=[3,3,3,3,3,3]
	progress.records["mastery:irish_meadows:quarry_loader"]={"clears":1,"best_stars":2}
	progress.records["mastery:irish_meadows:mining_truck"]={"clears":1,"best_stars":3}
	check(g._career_set_stage(0,Runtime.Progress.Mode.MASTERY),"actual read-only eligibility only")
func settled(index:int)->void:
	for h in [-55.0,-28.0,0.0,28.0,55.0]:
		g.aim_slider.value=h;await ticks(70)
		var p:Vector3=g.tire.global_position;var a:=deg_to_rad(h);var f:=Vector3(cos(a),0,sin(a))
		var desired:=GroundEyeCamera.ready_pose(g.camera,g.world,p,f)
		var error:float=g.camera.global_position.distance_to(desired.position)
		check(error<=.025 and envelope_margin()>=.02 and absf(g.camera.lens.focal_mm-24.0)<.01,"actual settled qualified heading "+str(h)+" tire "+str(index))
		print("READY SMOOTH SETTLED ",JSON.stringify({"id":Runtime.Progress.TIRE_IDS[index],"heading":h,"error_m":error,"margin_uv":envelope_margin(),"ground":g.camera.ground_eye_last}))
func capture(name:String)->void:
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output.path_join(name+".png"))==OK,"actual native "+name)
	RenderingServer.render_loop_enabled=false
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
	if DisplayServer.get_name()=="headless":output=""
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(20)
	configure()
	if not output.is_empty():
		# Native actual low-quality window, one-degree UI input across
		# previously observed side-switch and sampled continuous scene.
		g._select_tire(0);g.aim_slider.value=4.0;await ticks(80)
		await capture("01-actual-aim4-before")
		g.aim_slider.value=5.0
		for i in 6:
			await ticks(12);await capture("02-actual-aim5-ease-%02d"%i)
		var p:Vector3=g.tire.global_position;var f:=Vector3(cos(deg_to_rad(5.0)),0,sin(deg_to_rad(5.0)))
		await ticks(20)
		var desired:=GroundEyeCamera.ready_pose(g.camera,g.world,p,f)
		check(g.camera.global_position.distance_to(desired.position)<=.025 and envelope_margin()>=.02,"actual native settles exact target after one-degree side switch")
		await capture("03-actual-aim5-settled")
	else:
		for index in [0,14]:
			g._select_tire(index);await ticks(80)
			check(g.career.selected_id==Runtime.Progress.TIRE_IDS[index],"actual selected true-size class "+str(index))
			await sweep(index,1,6,"slow")
			await sweep(index,4,1,"fast")
			await settled(index)
	print("READY AIM SMOOTH QA ",checks," checks, ",failures," failures")
	quit(int(failures>0))
