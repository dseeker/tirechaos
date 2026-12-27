extends SceneTree
# Controlled local staging beside an existing real DEM target; actual
# Jolt contact and accepted ledger event. No target, score or signal injection.
const Progress=preload("res://scripts/career_progress.gd")
var checks:=0
var failures:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func _initialize()->void:call_deferred("run")
func run()->void:
	var g:Node3D=load("res://scenes/everest_nextgen_stage.tscn").instantiate()
	root.add_child(g)
	for i in 3:await physics_frame
	var p:=Progress.new()
	p.clean_stars=[3,3,3,3,3,3];p.mastery_stars=[3,3,3,3,3,3]
	p.selected_tire="heavy_truck"
	g.use_profile(p,Progress.Mode.MASTERY,true)
	for i in 5:await physics_frame
	check(g.state=="READY" and g.tire.mass>10.0,"actual geographic career heavy tire using fixture eligibility")
	var target_body:RigidBody3D
	var summit:Vector3=g.world.summit_position()
	var closest:=INF
	for b in g.targets.live.values():
		var d:float=b.position.distance_to(summit)
		if d<closest:
			target_body=b;closest=d
	if target_body==null:
		var candidate:Dictionary={}
		for list in g.targets.placements.values():
			for item in list:
				var dist:float=item.position.distance_to(Vector2(summit.x,summit.z))
				if dist<closest:closest=dist;candidate=item
		if not candidate.is_empty():
			var site:=Vector3(candidate.position.x,g.world.height(candidate.position.x,candidate.position.y)+1.0,candidate.position.y)
			g.world.request_chunks(site)
			g.targets.sync(site)
			target_body=g.targets.live.get(candidate.id)
	check(is_instance_valid(target_body),"existing authored geographic target available, not injected")
	if not is_instance_valid(target_body):quit(1);return
	var id:String=target_body.get_meta("target_id")
	var target_extent:=1.0
	var shape:Shape3D=target_body.get_child(0).shape
	if shape is SphereShape3D:target_extent=shape.radius
	elif shape is BoxShape3D:target_extent=shape.size.y*.5
	g.launch(8.0,90.0)
	var pos:Vector3=target_body.position+Vector3.UP*(target_extent+g.radius+1.6)
	g.tire.position=pos;g.last_position=pos
	g.tire.linear_velocity=Vector3.DOWN*14.0;g.tire.angular_velocity=Vector3.ZERO
	g.director.start_measurement(g.tire)
	var hit:=false
	for i in 240:
		await physics_frame
		if g.director.impact_cinematic.active:hit=true;break
		if g.state!="RUNNING":break
	check(hit and g.hit_ids.has(id) and g.physical_hits>0,"real solver manifold accepted specific actual target and starts orbit")
	if not hit:quit(1);return
	var seq:ImpactCinematic=g.director.impact_cinematic
	var init:Vector3=g.director.position-g.tire.position
	var max_rel:=0.0
	var max_angle:=0.0
	var mm_lo:=INF
	var mm_hi:=0.0
	var least:=1.0
	var min_altitude_gap:=INF
	var frames:=0
	var framed:=0
	var max_pair:=0
	var pair_ok:=0
	var last_print:=-1
	for i in 700:
		await physics_frame
		if not seq.active:break
		var rel:Vector3=g.director.position-g.tire.position
		max_rel=maxf(max_rel,rel.distance_to(init))
		var a:=Vector2(init.x,init.z);var b:=Vector2(rel.x,rel.z)
		if a.length()>.1 and b.length()>.1:max_angle=maxf(max_angle,absf(a.angle_to(b)))
		mm_lo=minf(mm_lo,g.director.optic.focal_mm);mm_hi=maxf(mm_hi,g.director.optic.focal_mm)
		least=minf(least,Engine.time_scale)
		min_altitude_gap=minf(min_altitude_gap,g.director.position.y-g.world.height(g.director.position.x,g.director.position.z))
		frames+=1
		if g.director.is_position_in_frustum(g.tire.position):framed+=1
		if seq.paired and seq.elapsed>.45 and seq.elapsed<2.8:
			max_pair+=1
			if g.director.is_position_in_frustum(g.tire.position) and g.director.is_position_in_frustum(seq.last_target):pair_ok+=1
		var mark:=floori(seq.elapsed*2)
		if mark!=last_print:
			last_print=mark
			print("EVEREST IMPACT FRAME ",JSON.stringify(seq.snapshot(g.director,g.tire.position)))
	check(not seq.active and absf(seq.elapsed-4.0)<.02,"true-scale impact orbit completes in real four seconds")
	check(max_rel>1.0 and max_angle>1.0,"geographic camera actually orbits the moving contact pair")
	check(mm_hi-mm_lo>8.0,"geographic focal-length animation")
	check(least<=.35 and is_equal_approx(Engine.time_scale,1.0),"true-scale slowed physics recovers live time")
	# Automatic director now intentionally resumes the ground-relative
	# Skate camera after genuine impact. Verify the actual subsequent
	# rig update, not merely a renamed enum; explicit manual choices
	# are independently exercised through real C in the cliff fixture.
	check(g.director.manual_view==0 and g.director.view==EverestScaleDirector.View.SKATE and g.director.skate.active,"geographic automatic orbit hands off to default Skate")
	var resumed:=false
	for i in 12:
		await physics_frame
		var follow:Dictionary=g.director.skate.snapshot()
		if g.director.view==EverestScaleDirector.View.SKATE and g.director.skate.active and not follow.is_empty():
			resumed=bool(follow.framed) and bool(follow.camera_sphere_clear) and g.director.is_position_in_frustum(g.tire.global_position);break
	check(resumed,"actual resumed geographic Skate rig step is framed and sphere-safe")
	check(min_altitude_gap>.35,"camera remains above real DEM")
	check(frames>30 and float(framed)/maxi(1,frames)>.90,"geographic tire stays framed")
	check(max_pair==0 or float(pair_ok)/maxi(1,max_pair)>.85,"nearby actual hit pair composed together")
	print("EVEREST IMPACT SUMMARY elapsed ",seq.elapsed," relative m ",max_rel," angle ",max_angle," focal mm ",mm_lo,"→",mm_hi," min factor ",least," framed ",framed,"/",frames," pair ",pair_ok,"/",max_pair," terrain clearance ",min_altitude_gap," target ",id," score ",g.stage_score)
	print("EVEREST IMPACT QA ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
