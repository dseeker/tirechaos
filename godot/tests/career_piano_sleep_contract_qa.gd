extends SceneTree
## Actual Jolt source compound sleep/park/wake contract. Isolated scene, not gameplay.
## A finite sphere actor is explicitly staged; the full legal tire route is separate.
var checks:=0
var failures:=0
var rows:Array[Dictionary]=[]
func _initialize()->void:call_deferred("_run")
func ck(label:String,ok:bool)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func v(x:Vector3)->Array[float]:return [x.x,x.y,x.z]
func snap(body:CareerIntactPiano,phase:String,step:int)->Dictionary:
	return {"phase":phase,"step":step,"physics_frame":Engine.get_physics_frames(),"position":v(body.global_position),"basis":[v(body.global_basis.x),v(body.global_basis.y),v(body.global_basis.z)],"v":v(body.linear_velocity),"w":v(body.angular_velocity),"sleeping":body.sleeping,"server_sleeping":bool(PhysicsServer3D.body_get_state(body.get_rid(),PhysicsServer3D.BODY_STATE_SLEEPING)),"freeze":body.freeze,"parked":body.parked,"parked_sleeping":body.parked_sleeping,"parked_v":v(body.parked_v),"parked_w":v(body.parked_w),"contacts":body.physical_contact_count}
func _run()->void:
	if OS.get_environment("CAREER_PIANO_SLEEP_CONTRACT_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("career-piano-sleep-contract-qa"):
		printerr("isolated disposable user data required");quit(2);return
	if not CareerIntactPiano.enabled():printerr("actual base finite body flag required");quit(2);return
	var review:=CareerIntactPiano.sleep_review_enabled()
	var world:=Node3D.new();world.name="IsolatedPhysicalContract";root.add_child(world)
	var floor_body:=StaticBody3D.new();floor_body.collision_layer=1;floor_body.collision_mask=2|4
	var floor_shape:=CollisionShape3D.new();var floor_box:=BoxShape3D.new();floor_box.size=Vector3(40,1,40);floor_shape.shape=floor_box;floor_body.add_child(floor_shape);floor_body.position.y=-.5;world.add_child(floor_body)
	var parts:Array[Dictionary]=RegionalTargetCatalog.build(CareerIntactPiano.RECIPE)
	var body:=CareerIntactPiano.new()
	if not body.setup(parts):ck("actual source recipe intact compound accepted",false);quit(3);return
	world.add_child(body)
	# Exact original source-authored boxes define the seat. No later body pose writes.
	var bottom:=INF
	for piece in parts:
		var shape:BoxShape3D=piece.shape
		var trans:Transform3D=piece.transform
		bottom=minf(bottom,trans.origin.y-shape.size.y*.5)
	body.position.y+=.03-bottom
	var original_pose:=body.global_transform
	ck("actual original mass and 30 physical shapes",body.mass==88.0 and PhysicsServer3D.body_get_shape_count(body.get_rid())==30 and body.get_child_count()==60)
	ck("authored initial parked state does not pretend settled sleep",body.parked and body.freeze and not body.parked_sleeping)
	# First activation must let real gravity settle. Natural sleeping only.
	body.park(false)
	var settled:=false
	for i in 1800:
		await physics_frame
		rows.append(snap(body,"settle",i+1))
		if body.sleeping and bool(PhysicsServer3D.body_get_state(body.get_rid(),PhysicsServer3D.BODY_STATE_SLEEPING)):
			settled=true;break
	ck("actual natural body sleeps after physical settle",settled and body.global_position.distance_to(original_pose.origin)>.005 and body.linear_velocity.length()<.001 and body.angular_velocity.length()<.001)
	var settled_pose:=body.global_transform
	var settled_velocity:=body.linear_velocity
	var settled_spin:=body.angular_velocity
	body.park(true)
	rows.append(snap(body,"park",0))
	ck("actual park preserves source sleeping bit when enabled",not review or (body.parked_sleeping==settled and body.parked_v.is_equal_approx(settled_velocity) and body.parked_w.is_equal_approx(settled_spin)))
	for i in 24:
		await physics_frame;rows.append(snap(body,"park",i+1))
	ck("actual parked pose stays fixed",body.freeze and body.parked and body.global_transform.is_equal_approx(settled_pose))
	body.park(false)
	rows.append(snap(body,"resume",0))
	var all_sleep:=true
	var max_drift:=0.
	for i in 24:
		await physics_frame;rows.append(snap(body,"resume",i+1))
		all_sleep=all_sleep and body.sleeping and bool(PhysicsServer3D.body_get_state(body.get_rid(),PhysicsServer3D.BODY_STATE_SLEEPING))
		max_drift=maxf(max_drift,body.global_position.distance_to(settled_pose.origin))
	ck("actual restored solver sleep and zero physical drift before second actor",not review or (all_sleep and max_drift<.00001 and body.global_transform.is_equal_approx(settled_pose)))
	# This is an isolated source contract, not a game route. Stage a finite
	# sphere at a pre-contact location and release it exactly once.
	var actor:=RigidBody3D.new();actor.name="ContractSphere";actor.mass=205.;actor.collision_layer=4;actor.collision_mask=1|2;actor.continuous_cd=true;actor.freeze=true
	var sphere:=CollisionShape3D.new();var sphere_shape:=SphereShape3D.new();sphere_shape.radius=.42;sphere.shape=sphere_shape;actor.add_child(sphere);actor.position=Vector3(body.global_position.x-3.0,.48,body.global_position.z);world.add_child(actor)
	body.bind_sources(actor,world)
	var contacts:Array[Dictionary]=[]
	body.solver_contact.connect(func(d:Dictionary)->void:
		contacts.append({"direct":bool(d.direct),"actor_id":d.actor.get_instance_id(),"frame":int(d.physics_frame),"impulse":float(d.estimated_impulse_ns),"signed_gap":float(d.signed_gap_m),"before":v(d.body_before),"after":v(d.body_after),"incoming":v(d.incoming),"local_shape":int(d.local_shape),"other_shape":int(d.other_shape)}))
	actor.freeze=false;actor.linear_velocity=Vector3(6,0,0)
	var first_awake:=-1
	var before_move:=body.global_position
	for i in 360:
		await physics_frame
		var q:=snap(body,"real_actor",i+1);q.actor_pos=v(actor.global_position);q.actor_v=v(actor.linear_velocity);rows.append(q)
		if first_awake<0 and not body.sleeping:first_awake=i+1
	ck("real second actor wakes retained sleeping compound and transfers momentum",first_awake>0 and body.physical_contact_count>0 and not contacts.is_empty() and body.global_position.distance_to(before_move)>.05)
	if not contacts.is_empty():
		var c:Dictionary=contacts[0];ck("actual direct source actor, impulse, shape identity and gap",c.direct and int(c.actor_id)==actor.get_instance_id() and float(c.impulse)>=.045 and float(c.signed_gap)<=.0005 and int(c.local_shape)>=0 and int(c.other_shape)>=0)
	else:ck("actual direct source actor, impulse, shape identity and gap",false)
	var f:=FileAccess.open("user://career-piano-sleep-contract-witness.json",FileAccess.WRITE)
	if f==null:quit(4);return
	f.store_string(JSON.stringify({"isolated_not_gameplay":true,"sleep_review":review,"rows":rows,"contacts":contacts,"natural_settled":settled,"all_sleep_after_resume":all_sleep,"max_resume_drift_m":max_drift,"first_awake_step":first_awake,"checks":checks,"failures":failures}));f.close()
	print("CAREER_PIANO_SLEEP_CONTRACT %d/%d"%[checks-failures,checks]);quit(0 if failures==0 else 1)
