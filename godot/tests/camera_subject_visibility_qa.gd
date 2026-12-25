extends SceneTree
## Actual prior occluded Caldera site, then a legitimate natural release and
## multiple real player-selectable camera modes. No tire poses or fake hits.
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(4)
	for i in 3:g.career.progress.clean_stars[i]=2
	check(g._career_set_stage(3,CareerProgress.Mode.CAREER),"actual earned Caldera stage")
	await ticks(4)
	var w:MountainWorld=g.world;var geo:CalderaDistributedGeology=w.caldera_rock_landscape.distributed
	check(w.regional_profile is CalderaRadialRegion and w.regional_profile.dense_geometry and geo!=null,"actual rugged metre-scale stage and distributed physical geology")
	if geo==null:quit(1);return
	g.set_process(false);g.set_physics_process(false)
	var pick:Dictionary={}
	for d in geo.plans:
		if d.sector==1 and d.band==6 and d.id.ends_with("_0"):pick=d;break
	check(not pick.is_empty(),"actual previously black lower sector site")
	if pick.is_empty():quit(1);return
	var anchor:Vector3=pick.origin;w.sync_region(anchor);geo.sync(anchor,Vector3.ZERO,true);await ticks(2)
	var radial:=Vector3(anchor.x-CalderaRadialRegion.CRATER.x,0,anchor.z-CalderaRadialRegion.CRATER.y).normalized();var lateral:=Vector3.UP.cross(radial).normalized()
	var eye:=anchor+radial*14.0+lateral*18.0+Vector3.UP*7.0;eye.y=maxf(eye.y,w.surface_fx_height(eye.x,eye.z)+4.0)
	var subject:=anchor-radial*4.0+Vector3.UP*2.2
	var cam:DescentCamera=g.camera;cam.global_position=eye;cam.look_at(subject);cam.fov=64.0
	var origin:=CameraSubjectVisibility.subject_point(w,subject,.25)
	var before:=CameraSubjectVisibility.line_test(cam,w,origin,eye)
	check(not before.clear and float(before.hit_m)<origin.distance_to(eye),"actual prior lower-sector sightline is physically obstructed")
	var shot:=cam.shot;var fov:=cam.fov;var tire_position:Vector3=g.tire.position;var tire_velocity:Vector3=g.tire.linear_velocity;var score:int=g.stage_score
	var baseline:bool=not CameraSubjectVisibility.allowed()
	var changed:=cam.ensure_subject_visible(w,subject,.25)
	var after:=CameraSubjectVisibility.line_test(cam,w,origin,cam.global_position)
	check((changed and after.clear and cam.global_position.distance_to(eye)>.1) if not baseline else (not changed and not after.clear),"actual camera-only physical obstruction repaired or exact old baseline selected")
	check(cam.shot==shot and is_equal_approx(cam.fov,fov) and g.tire.position==tire_position and g.tire.linear_velocity==tire_velocity and g.stage_score==score,"camera repair preserves current lens, director shot, actual tire pose and score")
	print("CAMERA STATIC ACTUAL ",JSON.stringify({"before_eye":LabTrace.vec(eye),"after_eye":LabTrace.vec(cam.global_position),"subject":LabTrace.vec(subject),"before":before,"after":after,"diagnostic":cam.visibility_last}))
	# Return through the actual normal stage selection, not tire teleport.
	check(g._career_set_stage(3,CareerProgress.Mode.CAREER),"actual legal stage restart before natural launch")
	g.set_process(true);g.set_physics_process(true);await ticks(4)
	var long_route:= "--camera-long-route" in OS.get_cmdline_user_args()
	g._select_tire(5);g.slow_enabled=false;g.aim_slider.value=270.0 if long_route else 90.0;g.power_slider.value=g.power_slider.max_value;g.launch()
	var samples:=0;var clear_samples:=0;var min_clearance:=INF;var max_delta:=0.0;var max_queries:=0;var modes:Dictionary={};var shot_labels:Dictionary={}
	var prior:=g.camera.global_position as Vector3
	var tick_count:=0;var measured_mode_count:=0
	var shots:Array[int]=[DescentCamera.Shot.CHASE,DescentCamera.Shot.DRONE,DescentCamera.Shot.GOPRO,DescentCamera.Shot.OVERHEAD,DescentCamera.Shot.HERO,DescentCamera.Shot.FORMATION]
	for i in (6000 if long_route else 1200):
		if long_route and i==0:g.camera.manual=DescentCamera.Shot.DIRECTOR
		if not long_route and i%200==0:
			g.camera.manual=shots[floori(float(i)/200.0)];g.camera.shot_age=99.0;g.camera.gopro_anchored=false
			g.camera.formation.stop()
		await physics_frame
		if g.state!="RUNNING":break
		tick_count+=1
		if i%12!=0:continue
		await process_frame
		if g.state!="RUNNING":break
		var p:Vector3=g.tire.position;var pos:Vector3=g.camera.global_position
		var q:=CameraSubjectVisibility.subject_point(g.world,p,g.camera.subject_radius)
		var visibility:=CameraSubjectVisibility.line_test(g.camera,g.world,q,pos)
		var clearance:=pos.y-CameraSubjectVisibility.surface(g.world,pos)
		min_clearance=minf(min_clearance,clearance);max_delta=maxf(max_delta,pos.distance_to(prior));prior=pos
		if visibility.clear:clear_samples+=1
		var state:Dictionary=g.camera.visibility_last
		max_queries=maxi(max_queries,int(state.get("queries",0)));samples+=1
		modes[int(g.camera.manual)]=int(modes.get(int(g.camera.manual),0))+1
		shot_labels[int(g.camera.shot)]=true
		if i%120==0:print("CAMERA NATURAL SAMPLE ",JSON.stringify({"tick":i,"shot":g.camera.shot,"manual":g.camera.manual,"clear":visibility.clear,"clearance_m":clearance,"camera":LabTrace.vec(pos),"tire":LabTrace.vec(p),"fov":g.camera.fov,"visibility":state}))
	check(tick_count>=600 and samples>=40 and modes.size()>=(1 if long_route else 4),"actual camera movement through legal camera mode(s) during one real run")
	check(g.tire.position.is_finite() and g.camera.global_position.is_finite() and min_clearance>.25 and g.total_path>0,"actual camera and natural tire remain finite/above ground")
	if not baseline:check(clear_samples>=samples*.9 and g.camera.visibility_unresolved<samples,"actual final camera sightline remains clear on at least 90% of sampled moving frames")
	if long_route:check(g.total_path>400.0,"actual outward long terrain route, not a local camera fixture")
	print("CAMERA NATURAL ACTUAL ",JSON.stringify({"samples":samples,"clear_samples":clear_samples,"selected_modes":modes,"actual_shots":shot_labels.keys(),"ticks":tick_count,"minimum_camera_clearance_m":min_clearance,"max_sample_camera_movement_m":max_delta,"max_visibility_queries":max_queries,"visibility_corrections":g.camera.visibility_corrections,"visibility_unresolved":g.camera.visibility_unresolved,"mass":g.tire.mass,"position":LabTrace.vec(g.tire.position),"velocity":LabTrace.vec(g.tire.linear_velocity),"path_m":g.total_path,"score":g.stage_score,"hit_ids":g.career_hits.hits.keys(),"state":g.state}))
	print("CAMERA VISIBILITY QA checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
