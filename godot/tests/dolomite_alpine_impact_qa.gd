extends SceneTree
## Controlled actual local solver contact (not a natural launch). No geometry
## fit, target motion or injected score. Both exposed stone and real wood.
func _initialize()->void:call_deferred("run")
func run()->void:
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 2:g.career.progress.clean_stars[i]=2;g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(2,CareerProgress.Mode.CAREER):quit(2);return
	await physics_frame
	g._select_tire(3)
	var w:MountainWorld=g.world;var geo:=w.regional_upland_landscape as DolomiteAlpineLandscape
	if geo==null:quit(3);return
	var role:="subalpine conifer" if "--wood" in OS.get_cmdline_user_args() else "limestone crag"
	var sample:Dictionary={}
	for i in geo.plans.size():
		var d:Dictionary=geo.plans[i]
		if d.kind!=role:continue
		w.sync_region(d.origin);geo.sync(d.origin,Vector3.ZERO,true)
		await physics_frame
		if not geo.active.has(i):continue
		var body:StaticBody3D=geo.active[i]
		var col:CollisionShape3D=body.get_child(0)
		var faces:PackedVector3Array=(col.shape as ConcavePolygonShape3D).get_faces()
		for j in range(0,faces.size()-2,15):
			var a:=col.global_transform*faces[j];var b:=col.global_transform*faces[j+1];var c:=col.global_transform*faces[j+2]
			var mid:Vector3=(a+b+c)/3.0;var clearance:=mid.y-w.surface_fx_height(mid.x,mid.z)
			if clearance<.38 or clearance>1.3:continue
			var n:Vector3=(b-a).cross(c-a).normalized()
			if absf(n.y)>.28 or n.length()<.5:continue
			var approach:=mid+n*1.10
			if approach.y<w.surface_fx_height(approach.x,approach.z)+.36:continue
			var ray:=PhysicsRayQueryParameters3D.create(approach,mid-n*.06,1);ray.hit_back_faces=true
			var hit:=w.get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.get("collider")==body and hit.position.distance_to(mid)<.15:
				sample={"id":d.id,"start":approach,"n":n,"point":mid,"model":geo.models[d.sku].role};break
		if not sample.is_empty():break
	if sample.is_empty():push_error("No safe exposed authored face found");quit(4);return
	g.slow_enabled=false;g.launch();g.tire.global_position=sample.start
	var velocity:Vector3=-sample.n*8.0
	g.tire.linear_velocity=velocity;g.tire.angular_velocity=Vector3.ZERO
	var id:String="rigid:"+sample.id
	var contact:=false
	for i in 180:
		await physics_frame
		if g.career_hits.hits.has(id):contact=true;break
		if g.state!="RUNNING":break
	var evidence:Dictionary=g.career_hits.hits.get(id,{})
	var contact_ok:=contact and float(evidence.get("evidence_ns",0.0))>0.0 and float(evidence.get("speed_mps",0.0))>=3.0
	var score_ok:bool=g.stage_score>0 and evidence.get("category","")=="RIGID SCENERY"
	var response_ok:bool=g.tire.linear_velocity.is_finite() and g.tire.linear_velocity.length()<velocity.length()
	print("DOLOMITE CONTROLLED REAL IMPACT ",JSON.stringify({"role":role,"model":sample.model,"id":sample.id,"contact":contact,"evidence":evidence,"approach":LabTrace.vec(velocity),"exit_velocity":LabTrace.vec(g.tire.linear_velocity),"score":g.stage_score}))
	print(("PASS " if contact_ok else "FAIL ")+"actual Jolt contact and measured approach impulse")
	print(("PASS " if score_ok else "FAIL ")+"existing actual rigid scenery ledger score")
	print(("PASS " if response_ok else "FAIL ")+"actual solver speed response")
	quit(0 if contact_ok and score_ok and response_ok else 1)
