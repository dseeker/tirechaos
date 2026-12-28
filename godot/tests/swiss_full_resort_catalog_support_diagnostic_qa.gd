extends "res://tests/swiss_full_resort_catalog_physics_qa.gd"
## Passive post-solver terrain support inspection for red recipes. No body
## velocity/pose/collision/report-setting change. Real layer-1 terrain ray
## at actual lowest hull point, plus support family and finite body motion.
const DIAG=[
	{"recipe":"resort_map_board","tire":"heavy_truck","speed":10.,"settle":20},
	{"recipe":"ski_lift_sheave","tire":"heavy_truck","speed":10.,"settle":20},
	{"recipe":"snow_fence","tire":"heavy_truck","speed":10.,"settle":20},
	{"recipe":"snow_groomer_track","tire":"heavy_truck","speed":10.,"settle":0}
]
func inspect_support(world:SwissTerrain,body:RigidBody3D,tick:int,after_ticks:int)->Dictionary:
	var minimum:=INF;var v:=Vector3.ZERO;var local:=Vector3.ZERO;var chosen:CollisionShape3D
	for c in body.get_children():
		if not c is CollisionShape3D:continue
		for p in shape_points(c.shape):
			var q:Vector3=c.global_transform*p;var clear:=q.y-world.height(q.x,q.z)
			if clear<minimum:minimum=clear;v=q;local=p;chosen=c
	var floor:=world.height(v.x,v.z)
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(v.x,floor+4.,v.z),Vector3(v.x,floor-4.,v.z),1)
	var hit:=world.get_world_3d().direct_space_state.intersect_ray(ray)
	var h:Vector3=hit.get("position",Vector3.INF)
	return {"tick":tick,"after_hit_ticks":after_ticks,"algebraic_support_m":minimum,"actual_ray_support_m":v.y-h.y if h.is_finite() else null,"terrain_ray_error_m":h.y-floor if h.is_finite() else null,"ray_normal":vec(hit.get("normal",Vector3.ZERO)),"point":vec(v),"local_vertex":vec(local),"part_name":str(chosen.name) if chosen!=null else "NONE","part_index":chosen.get_index() if chosen!=null else -1,"shape_type":chosen.shape.get_class() if chosen!=null else "NONE","part_origin":vec(chosen.global_position) if chosen!=null else [],"body_pos":vec(body.global_position),"body_rotation":vec(body.global_rotation),"body_v":vec(body.linear_velocity),"body_w":vec(body.angular_velocity),"sleep":body.sleeping,"mass":body.mass,"contact_report_limit":body.max_contacts_reported,"monitor":body.contact_monitor}
func run()->void:
	check(Catalog.allowed(),"explicit optional catalog positive for bounded other14 source fixture")
	if not Catalog.allowed():quit(1);return
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"
	var world:=SwissTerrain.new();root.add_child(world)
	for i in SwissTerrain.POND_LOCS.size():
		var p:Vector2=SwissTerrain.POND_LOCS[i]
		world.ponds.append({"center":p,"radius":22. if i==3 else 24.,"depth":.38,"level":SwissTerrain.DEM.height(p.x,p.y)-.30})
	var landmarks:=SwissLandmarks.new();root.add_child(landmarks);landmarks.configure(world,false)
	var registry:=SwissTargetField.new();root.add_child(registry);registry.configure(world,true,landmarks)
	check(registry.source_count==8976 and registry.resort_catalog_sites.size()==68,"actual full registered source field and 17 recipe placements")
	for rec in DIAG:
		var options:=source_cases(registry,world,rec.recipe)
		check(not options.is_empty(),"one predeclared highest normal registered real tile seat "+rec.recipe)
		if options.is_empty():continue
		await run_case(world,landmarks,options[0].spec,rec)
	check(before==(FileAccess.get_sha256(CareerProgress.SAVE_PATH) if FileAccess.file_exists(CareerProgress.SAVE_PATH) else "missing"),"ordinary career save unchanged")
	registry.queue_free();world.queue_free();landmarks.queue_free();await process_frame
	print("SWISS SUPPORT DIAGNOSTIC ",checks-bad,"/",checks," failures=",bad);quit(int(bad>0))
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
	var motion:=0.;var peak:=0.;var after_ticks:=0;var below_ticks:=0;var accepted:Dictionary={};var worst_row:Dictionary={};var first_below:Dictionary={};var support_samples:Array[Dictionary]=[]
	for i in 240:
		await physics_frame
		if stage.pending_hits.has(spec.id) and accepted.is_empty():
			var h:Dictionary=stage.pending_hits[spec.id];accepted={"point":vec(h.point),"incoming":vec(h.incoming),"impulse":h.impulse,"frame":Engine.get_physics_frames()}
		stage._apply_target_hits()
		var clear:=support(world,body);min_support=minf(min_support,clear);below_ticks+=int(clear<-.035)
		if clear<-.035 and first_below.is_empty():first_below=inspect_support(world,body,i,after_ticks)
		if worst_row.is_empty() or clear<float(worst_row.get("algebraic_support_m",INF)):worst_row=inspect_support(world,body,i,after_ticks)
		if i in [0,5,10,20,40,60,90,120,180,239]:support_samples.append(inspect_support(world,body,i,after_ticks))
		motion=maxf(motion,body.global_position.distance_to(settled_pos));peak=maxf(peak,body.linear_velocity.length())
		if stage.hit_ids.has(spec.id):after_ticks+=1
		if after_ticks>=90:break
	check(not accepted.is_empty() and float(accepted.impulse)>0. and stage.physical_hits==1 and stage.stage_score==440 and field.struck.has(spec.id) and stage.ledger.hits.size()==1,rec.recipe+" actual Jolt solver contact accepted once, existing 440 score and ID")
	check(motion>.02 and peak>.05 and min_support>=-.035 and below_ticks==0,rec.recipe+" actual finite target displacement and strict unmonitored terrain support through impact")
	print("FULL_SWISS_CATALOG_PHYSICS ",JSON.stringify({"id":spec.id,"recipe":rec.recipe,"tire":rec.tire,"mass_kg":body.mass,"original_mass_kg":spec.mass,"tire_mass_kg":tire.mass,"settle_ticks":rec.settle,"start":vec(start),"target_source_seat":vec(source_pose.origin),"target_before_launch":vec(settled_pos),"source_support_m":source_support,"min_hull_support_m":min_support,"below_ticks":below_ticks,"accepted":accepted,"witness_count":witness.size(),"score":stage.stage_score,"hit_count":stage.physical_hits,"peak_target_speed_mps":peak,"max_target_displacement_m":motion,"contact_report_limit":body.max_contacts_reported,"body_monitor":body.contact_monitor,"after_ticks":after_ticks}))
	print("SWISS ACTUAL SUPPORT DIAG ",JSON.stringify({"recipe":rec.recipe,"id":spec.id,"first_below":first_below,"worst":worst_row,"samples":support_samples}));tire.everest_target_contact_sink=Callable();stage.free();tire.queue_free();sound.queue_free();field.queue_free();world.fine[key].queue_free();world.fine.erase(key);world.coarse[key].queue_free();world.coarse.erase(key);await process_frame
