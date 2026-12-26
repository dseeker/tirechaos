extends SceneTree
# Diagnostic only: a staged tire approach to an existing authored source
# mesh. Geometry is never fitted to this tire or repositioned. Score/hit
# evidence must arise solely from genuine Jolt contact callbacks.
func _initialize()->void:call_deferred("run")
func run()->void:
	var g:Node3D=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 6:g.career.progress.clean_stars[i]=2 if i<3 else 0
	if not g._career_set_stage(3,CareerProgress.Mode.CAREER):quit(2);return
	await physics_frame
	var w:MountainWorld=g.world
	var geo:CalderaDistributedGeology=w.caldera_rock_landscape.distributed
	if geo==null:quit(3);return
	var sample:Dictionary={}
	for i in geo.plans.size():
		var d:Dictionary=geo.plans[i]
		if d.sku!=2 or d.band<2:continue
		w.sync_region(d.origin);geo.sync(d.origin,Vector3.ZERO,true)
		await physics_frame
		if not geo.active.has(i):continue
		var b:StaticBody3D=geo.active[i]
		var col:CollisionShape3D=b.get_child(0)
		var src:PackedVector3Array=(col.shape as ConcavePolygonShape3D).get_faces()
		for j in range(0,src.size()-2,57):
			var a:Vector3=col.global_transform*src[j]
			var c:Vector3=col.global_transform*src[j+1]
			var e:Vector3=col.global_transform*src[j+2]
			var mid:Vector3=(a+c+e)/3.0
			if mid.y<w.surface_fx_height(mid.x,mid.z)+.60:continue
			var n:Vector3=(c-a).cross(e-a).normalized()
			if absf(n.y)>.30 or n.length()<.5:continue
			var approach:=mid+n*1.05
			if approach.y<w.surface_fx_height(approach.x,approach.z)+.42:continue
			var q:=PhysicsRayQueryParameters3D.create(approach,mid-n*.06,1)
			q.hit_back_faces=true
			var hit:=w.get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty() and hit.collider==b and hit.position.distance_to(mid)<.15:
				sample={"id":d.id,"start":approach,"n":n,"point":mid}
				break
		if not sample.is_empty():break
	if sample.is_empty():push_error("No safe exposed authored face found");quit(4);return
	# Real game launch arms the clean shot; only the diagnostic fixture seats
	# the actual tire for a local impact, not a claimed natural run.
	g.slow_enabled=false;g.launch()
	g.tire.position=sample.start
	var velocity:Vector3=-sample.n*7.0
	g.tire.linear_velocity=velocity
	g.tire.angular_velocity=Vector3.ZERO
	var id:String="rigid:"+sample.id
	var physical_contact:=false
	for i in 180:
		await physics_frame
		if g.career_hits.hits.has(id):physical_contact=true;break
		if g.state!="RUNNING":break
	print("DISTRIBUTED STAGED REAL IMPACT ",JSON.stringify({"id":sample.id,"approach":LabTrace.vec(velocity),"contact":physical_contact,"hit":g.career_hits.hits.get(id,{}),"tire_velocity_after":LabTrace.vec(g.tire.linear_velocity),"score":g.stage_score,"stream":geo.snapshot()}))
	var evidence:Dictionary=g.career_hits.hits.get(id,{})
	var contact_ok:=physical_contact and float(evidence.get("evidence_ns",0.0))>0.0 and float(evidence.get("speed_mps",0.0))>=3.0
	var score_ok:bool=g.stage_score>0 and evidence.get("category","")=="RIGID SCENERY"
	var response_ok:bool=g.tire.linear_velocity.is_finite() and g.tire.linear_velocity.length()<velocity.length()
	print(("PASS " if contact_ok else "FAIL ")+"actual authored scan face contact with measured approach and solver impulse")
	print(("PASS " if score_ok else "FAIL ")+"existing physical rigid scenery hit scores through career ledger")
	print(("PASS " if response_ok else "FAIL ")+"actual tire response loses speed after anchored scan collision")
	quit(0 if contact_ok and score_ok and response_ok else 1)
