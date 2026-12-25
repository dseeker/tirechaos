extends SceneTree
## Explicit controlled local contact with a real atlas-authored scanned rock.
## Separate from normal career proof; position/velocity set only in this test.
func _initialize()->void:call_deferred("run")
func run()->void:
	var g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g)
	for i in 4:await physics_frame
	for i in 2:g.career.progress.clean_stars[i]=2;g.career.progress.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	if not g._career_set_stage(2,CareerProgress.Mode.CAREER):quit(2);return
	for i in 4:await physics_frame
	var w:MountainWorld=g.world;var p:=w.regional_profile as DolomiteSurveyTerrain;var h:=w.regional_upland_landscape as DolomiteSurveyHabitat
	if p==null or h==null:quit(3);return
	g._select_tire(3);g.slow_enabled=false;g.set_physics_process(false);g.set_process(false)
	var sample:Dictionary={}
	for index in range(0,h.plans.size(),maxi(1,h.plans.size()/95)):
		var d:Dictionary=h.plans[index];var q:Vector2=d.p
		if d.kind!="talus block" or p.normal_at(q.x,q.y).y<.83:continue
		w.sync_region(Vector3(q.x,p.height(q.x,q.y),q.y));h.sync(Vector3(q.x,p.height(q.x,q.y),q.y),Vector3.ZERO,true);await physics_frame
		if not h.active.has(index):continue
		var body:StaticBody3D=h.active[index];var children:=body.find_children("*","CollisionShape3D",true,false)
		if children.is_empty():continue
		var exact:=children[0] as CollisionShape3D;var faces:PackedVector3Array=(exact.shape as ConcavePolygonShape3D).get_faces()
		for k in range(0,faces.size()-2,maxi(3,(faces.size()/150)*3)):
			var aa:Vector3=exact.global_transform*faces[k];var bb:Vector3=exact.global_transform*faces[k+1];var cc:Vector3=exact.global_transform*faces[k+2]
			var point:Vector3=(aa+bb+cc)/3.0;var normal:Vector3=(bb-aa).cross(cc-aa).normalized()
			if absf(normal.y)>.37 or point.y<w.surface_fx_height(point.x,point.z)+.38:continue
			for sign in [1.0,-1.0]:
				var dir:=normal*float(sign);var start:=point+dir*1.1
				if start.y<w.surface_fx_height(start.x,start.z)+.42:continue
				var query:=PhysicsRayQueryParameters3D.create(start,point-dir*.13,1);query.hit_back_faces=true
				var hit:=w.get_world_3d().direct_space_state.intersect_ray(query)
				if hit.get("collider")==body:sample={"id":d.id,"start":start,"normal":dir,"point":point};break
			if not sample.is_empty():break
		if not sample.is_empty():break
	if sample.is_empty():push_error("No reachable rock source collision face");quit(4);return
	g.launch();g.tire.global_position=sample.start
	var velocity:Vector3=-sample.normal*8.0;g.tire.linear_velocity=velocity;g.tire.angular_velocity=Vector3.ZERO
	w.sync_region(sample.start,velocity);h.sync(sample.start,velocity,true)
	g.set_physics_process(true);g.set_process(true)
	var id:String="rigid:"+sample.id
	for i in 180:
		await physics_frame
		if g.career_hits.hits.has(id) or g.state!="RUNNING":break
	var e:Dictionary=g.career_hits.hits.get(id,{})
	var passed:bool=float(e.get("evidence_ns",0.0))>0.0 and float(e.get("speed_mps",0.0))>=3.0 and e.get("category","")=="RIGID SCENERY" and g.stage_score>0
	print("SCHLERN CONTROLLED IMPACT ",JSON.stringify({"id":id,"ledger":e,"score":g.stage_score,"approach_velocity":LabTrace.vec(velocity),"actual_after":LabTrace.vec(g.tire.linear_velocity),"real_ground_elevation":p.absolute_elevation(sample.point.x,sample.point.z)}))
	print(("PASS " if passed else "FAIL ")+"actual Jolt surveyed talus collision with real impulse and normal scoring")
	quit(0 if passed else 1)
