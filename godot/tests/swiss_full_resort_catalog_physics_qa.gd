extends SceneTree
# Compact real current source 10m Swiss collision tile, actual registered
# source assembly, real production stream/unpark and geographic hit ledger.
# Tire initial launch condition is staged once, normal stock tire parameters;
# no target reposition, no artificial velocity/impulse during contact.
const Catalog=preload("res://scripts/swiss/swiss_full_resort_catalog.gd")
const Stage=preload("res://scripts/swiss/swiss_nextgen_stage.gd")
const CASES=[{"recipe":"ski_goggles_case","tire":"adult_bike","speed":8.,"settle":0},{"recipe":"ski_rack","tire":"heavy_truck","speed":10.,"settle":20},{"recipe":"snow_cannon_shell","tire":"monster_truck","speed":10.,"settle":0}]
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(v:bool,s:String)->void:
	checks+=1;bad+=int(not v);print("PASS " if v else "FAIL ",s)
func frames(n:int)->void:
	for i in n:await physics_frame
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func shape_points(shape:Shape3D)->PackedVector3Array:
	if shape is BoxShape3D:
		var points:=PackedVector3Array();var b:=AABB(-shape.size*.5,shape.size)
		for i in 8:points.append(b.get_endpoint(i))
		return points
	return shape.points if shape is ConvexPolygonShape3D else PackedVector3Array()
func support(world:SwissTerrain,body:RigidBody3D)->float:
	var minimum:=INF
	for c in body.get_children():
		if not c is CollisionShape3D:continue
		for p in shape_points(c.shape):
			var q:Vector3=c.global_transform*p
			minimum=minf(minimum,q.y-world.height(q.x,q.z))
	return minimum
func tile_safe(world:SwissTerrain,p:Vector2)->bool:
	var o:=world._chunk_origin(world._chunk_key(Vector3(p.x,0.,p.y)));var local:=p-Vector2(o.x,o.z)
	return minf(local.x,local.y)>5. and maxf(local.x,local.y)<SwissTerrain.CHUNK_M-5.
func source_cases(field:SwissTargetField,world:SwissTerrain,recipe:String)->Array[Dictionary]:
	var options:Array[Dictionary]=[]
	for list in field.placements.values():
		for spec in list:
			if str(spec.get("full_resort_recipe",""))!=recipe:continue
			var p:Vector2=spec.position
			if not tile_safe(world,p):continue
			var n:=world.normal_at(p.x,p.y)
			options.append({"spec":spec,"merit":n.y})
	options.sort_custom(func(a,b):return float(a.merit)>float(b.merit))
	return options
func clear_ray(world:SwissTerrain,body:RigidBody3D,pos:Vector3)->bool:
	for child in body.get_children():
		if not child is CollisionShape3D:continue
		var ray:=PhysicsRayQueryParameters3D.create(pos,child.global_position,1|2)
		var h:=world.get_world_3d().direct_space_state.intersect_ray(ray)
		if h.get("collider")==body:return true
	return false
func run()->void:
	check(Catalog.allowed(),"explicit optional catalog positive for compact physics fixture")
	if not Catalog.allowed():quit(1);return
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var world:=SwissTerrain.new();root.add_child(world)
	for i in SwissTerrain.POND_LOCS.size():
		var p:Vector2=SwissTerrain.POND_LOCS[i]
		world.ponds.append({"center":p,"radius":22. if i==3 else 24.,"depth":.38,"level":SwissTerrain.DEM.height(p.x,p.y)-.30})
	var landmarks:=SwissLandmarks.new();root.add_child(landmarks);landmarks.configure(world,false)
	var registry:=SwissTargetField.new();root.add_child(registry);registry.configure(world,true,landmarks)
	check(registry.source_count==8976 and registry.resort_catalog_sites.size()==68,"actual full registered source field and 17 recipe placements")
	for rec in CASES:
		var options:=source_cases(registry,world,rec.recipe)
		check(not options.is_empty(),"actual registered recipe seat with resident tile clearance "+rec.recipe)
		if options.is_empty():continue
		await run_case(world,landmarks,options[0].spec,rec)
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save unchanged")
	registry.queue_free();world.queue_free();landmarks.queue_free();await process_frame
	print("SWISS FULL CATALOG PHYSICS ",checks-bad,"/",checks," failures=",bad);quit(int(bad>0))
func run_case(world:SwissTerrain,landmarks:Node,spec:Dictionary,rec:Dictionary)->void:
	var p:Vector2=spec.position;var key:=world._chunk_key(Vector3(p.x,0.,p.y))
	var coarse:=MeshInstance3D.new();world.add_child(coarse);world.coarse[key]=coarse;world._activate(key)
	await frames(2)
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(p.x,world.height(p.x,p.y)+5.,p.y),Vector3(p.x,world.height(p.x,p.y)-5.,p.y),1)
	var ground:=world.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not ground.is_empty() and absf(ground.position.y-world.height(p.x,p.y))<.015,rec.recipe+" actual source terrain ray")
	# One already registered site isolated to exercise normal production sync
	# and 12m unpark without importing the full geographic visual scene.
	var field:=SwissTargetField.new();root.add_child(field);field.world=world;field.visual=true;field.resort_landmarks=landmarks;field.placements[key]=[spec]
	var focus:=Vector3(p.x,world.height(p.x,p.y),p.y)
	field.sync(focus)
	var body:RigidBody3D=field.live.get(spec.id)
	check(is_instance_valid(body) and body.freeze and body.get_meta("full_resort_gear",false),rec.recipe+" actual frozen source compound in normal local target sync")
	if not is_instance_valid(body):field.queue_free();return
	var source_pose:=body.global_transform;var min_support:=support(world,body);var source_support:=min_support
	for i in 3:await physics_frame;field.sync(focus)
	check(not body.freeze and field.unpark_count==1 and not body.contact_monitor and body.max_contacts_reported==0,rec.recipe+" actual fourth-tick unpark, unmonitored body original settings")
	for i in int(rec.settle):await physics_frame;min_support=minf(min_support,support(world,body))
	var settled_pos:=body.global_position
	var stage=Stage.new();stage.world=world;stage.targets=field;stage.state="RUNNING";stage.elapsed=0.;stage.ledger=CareerHitLedger.new();stage.ledger.reset(4);stage.ledger.begin_launch();stage.career.selected_id=rec.tire
	var sound=preload("res://scripts/geographic_foley.gd").new();root.add_child(sound);stage.geographic_foley=sound;sound.reset_contact(4)
	var ts:Dictionary=stage.career.stock_spec()
	var downhill:=Vector2(world.normal_at(p.x,p.y).x,world.normal_at(p.x,p.y).z)
	if downhill.length()<.05:downhill=Vector2.RIGHT
	downhill=downhill.normalized()
	var start:=Vector3.INF;var direction:=Vector2.ZERO
	var center:=body.to_global(body.center_of_mass)
	for offset in [0.,20.,-20.,45.,-45.,90.,-90.,180.]:
		var away:=downhill.rotated(deg_to_rad(offset));var start_xz:=Vector2(center.x,center.z)-away*2.7
		if not tile_safe(world,start_xz) or not FreeExplorePlacement.unsafe(world,start_xz,ts).is_empty():continue
		var pos:=Vector3(start_xz.x,FreeExplorePlacement.seat_y(world,start_xz,ts,atan2(away.y,away.x)),start_xz.y)
		if clear_ray(world,body,pos):start=pos;direction=away;break
	check(start.is_finite(),rec.recipe+" actual normal terrain seat and clear ray to same compound")
	if not start.is_finite():
		stage.free();sound.queue_free();field.queue_free();world.fine[key].queue_free();world.fine.erase(key);world.coarse[key].queue_free();world.coarse.erase(key);await process_frame;return
	var tire:=TireDeformableBody.new();tire.mass=float(ts.mass);tire.inertia=CareerRuntime.ring_inertia(ts);tire.linear_damp=float(ts.linear_damp);tire.angular_damp=float(ts.angular_damp);tire.freeze=true;tire.continuous_cd=true;tire.contact_monitor=true;tire.max_contacts_reported=24;tire.collision_layer=4;tire.collision_mask=1|2;tire.deformation.configure(ts,0)
	var pm:=PhysicsMaterial.new();pm.friction=float(ts.friction);pm.bounce=float(ts.bounce);tire.physics_material_override=pm
	var cs:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=float(ts.radius);cylinder.height=float(ts.width);cs.shape=cylinder;cs.rotation.x=PI/2.;tire.add_child(cs)
	var witness:Array[Dictionary]=[]
	tire.everest_target_contact_sink=func(hit_body,point,incoming,impulse):
		if hit_body==body:
			stage._solver_target_contact(hit_body,point,incoming,impulse)
			witness.append({"point":vec(point),"incoming":vec(incoming),"impulse":impulse,"frame":Engine.get_physics_frames()})
	stage.tire=tire;root.add_child(tire);var d:=Vector3(direction.x,0.,direction.y)
	tire.position=start;tire.rotation.y=atan2(-d.z,d.x);tire.freeze=false;tire.linear_velocity=d*float(rec.speed);tire.angular_velocity=Vector3.UP.cross(d)*CareerLaunchProfile.launch_spin(float(rec.speed),float(ts.radius))
	var motion:=0.;var peak:=0.;var after_ticks:=0;var below_ticks:=0;var accepted:Dictionary={}
	for i in 240:
		await physics_frame
		if stage.pending_hits.has(spec.id) and accepted.is_empty():
			var h:Dictionary=stage.pending_hits[spec.id];accepted={"point":vec(h.point),"incoming":vec(h.incoming),"impulse":h.impulse,"frame":Engine.get_physics_frames()}
		stage._apply_target_hits()
		var clear:=support(world,body);min_support=minf(min_support,clear);below_ticks+=int(clear<-.035)
		motion=maxf(motion,body.global_position.distance_to(settled_pos));peak=maxf(peak,body.linear_velocity.length())
		if stage.hit_ids.has(spec.id):after_ticks+=1
		if after_ticks>=90:break
	check(not accepted.is_empty() and float(accepted.impulse)>0. and stage.physical_hits==1 and stage.stage_score==440 and field.struck.has(spec.id) and stage.ledger.hits.size()==1,rec.recipe+" actual Jolt solver contact accepted once, existing 440 score and ID")
	check(motion>.02 and peak>.05 and min_support>=-.035 and below_ticks==0,rec.recipe+" actual finite target displacement and strict unmonitored terrain support through impact")
	print("FULL_SWISS_CATALOG_PHYSICS ",JSON.stringify({"id":spec.id,"recipe":rec.recipe,"tire":rec.tire,"mass_kg":body.mass,"original_mass_kg":spec.mass,"tire_mass_kg":tire.mass,"settle_ticks":rec.settle,"start":vec(start),"target_source_seat":vec(source_pose.origin),"target_before_launch":vec(settled_pos),"source_support_m":source_support,"min_hull_support_m":min_support,"below_ticks":below_ticks,"accepted":accepted,"witness_count":witness.size(),"score":stage.stage_score,"hit_count":stage.physical_hits,"peak_target_speed_mps":peak,"max_target_displacement_m":motion,"contact_report_limit":body.max_contacts_reported,"body_monitor":body.contact_monitor,"after_ticks":after_ticks}))
	tire.everest_target_contact_sink=Callable();stage.free();tire.queue_free();sound.queue_free();field.queue_free();world.fine[key].queue_free();world.fine.erase(key);world.coarse[key].queue_free();world.coarse.erase(key);await process_frame
