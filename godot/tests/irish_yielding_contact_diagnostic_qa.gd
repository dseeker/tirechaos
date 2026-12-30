extends SceneTree
## Actual direct-manifold diagnosis only. Preserve every original strict physical gate.
## Does not claim natural Ireland layout/score/actual public gameplay.
var checks:=0
var failures:=0
class SourcePropProbe extends IrishYieldingProp:
	var actual_manifolds:Array[Dictionary]=[]
	var actual_source_samples:Array[Dictionary]=[]
	func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
		if not parked and not retired:
			if is_instance_valid(source):
				var sample:Vector3=source.get_meta("career_pre_impact_v",Vector3.ZERO)
				actual_source_samples.append({"frame":Engine.get_physics_frames(),"source_id":source.get_instance_id(),"source_v":[source.linear_velocity.x,source.linear_velocity.y,source.linear_velocity.z],"cached_source_v":[prior_source_velocity.x,prior_source_velocity.y,prior_source_velocity.z],"prop_prev_v":[prev_v.x,prev_v.y,prev_v.z],"has_game_sample":source.has_meta("career_pre_impact_v"),"actual_game_sample":[sample.x,sample.y,sample.z],"actual_contact_count":state.get_contact_count()})
			for i in state.get_contact_count():
				var other_actor:=state.get_contact_collider_object(i) as RigidBody3D
				if not _is_actor(other_actor):continue
				var normal:=state.get_contact_local_normal(i);var point:=state.get_contact_local_position(i);var counterpart:=state.get_contact_collider_position(i)
				var impulse:=state.get_contact_impulse(i);var incoming:Vector3=other_actor.get_meta("career_pre_impact_v",prior_source_velocity if other_actor==source else other_actor.linear_velocity)
				var now:=Engine.get_physics_frames();var aid:=other_actor.get_instance_id()
				actual_manifolds.append({"frame":now,"direct":other_actor==source,"other_id":aid,"shape":state.get_contact_local_shape(i),"other_shape":state.get_contact_collider_shape(i),"impulse":[impulse.x,impulse.y,impulse.z],"impulse_ns":impulse.length(),"normal":[normal.x,normal.y,normal.z],"normal_length":normal.length(),"point":[point.x,point.y,point.z],"other_point":[counterpart.x,counterpart.y,counterpart.z],"signed_gap":normal.dot(point-counterpart),"relative_speed":(incoming-prev_v).length(),"since_last_accepted":now-int(last_actor_ticks.get(aid,-999)),"incoming":[incoming.x,incoming.y,incoming.z],"prev_v":[prev_v.x,prev_v.y,prev_v.z],"body_v":[state.linear_velocity.x,state.linear_velocity.y,state.linear_velocity.z]})
		super._integrate_forces(state)
class SourceTireProbe extends RigidBody3D:
	var target_body:RigidBody3D
	var actual_manifolds:Array[Dictionary]=[]
	func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
		if not is_instance_valid(target_body):return
		for i in state.get_contact_count():
			var other_actor:=state.get_contact_collider_object(i) as RigidBody3D
			if other_actor!=target_body:continue
			var normal:=state.get_contact_local_normal(i);var point:=state.get_contact_local_position(i);var counterpart:=state.get_contact_collider_position(i);var impulse:=state.get_contact_impulse(i)
			actual_manifolds.append({"frame":Engine.get_physics_frames(),"other_id":other_actor.get_instance_id(),"shape":state.get_contact_local_shape(i),"other_shape":state.get_contact_collider_shape(i),"impulse":[impulse.x,impulse.y,impulse.z],"impulse_ns":impulse.length(),"normal":[normal.x,normal.y,normal.z],"normal_length":normal.length(),"point":[point.x,point.y,point.z],"other_point":[counterpart.x,counterpart.y,counterpart.z],"signed_gap":normal.dot(point-counterpart),"body_v":[state.linear_velocity.x,state.linear_velocity.y,state.linear_velocity.z]})
func _initialize()->void:call_deferred("_run")
func ck(label:String,ok:bool)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func v(x:Vector3)->Array[float]:return [x.x,x.y,x.z]
func check_actual_stock_carton(label_text:String,recipe_meta:String)->void:
	# Actual existing DescentTarget._ready and genuine CareerLightCarton
	# shape/mass/park state, not just registry predicate. No staged run here.
	var game:=Node3D.new();root.add_child(game)
	var world:=Node3D.new();game.add_child(world)
	var targets:=Node3D.new();world.add_child(targets)
	var target:=DescentTarget.new();target.target_id="ISOLATED-CARTON-FALLBACK";target.kind=0;target.career_light_mass=.18
	if not recipe_meta.is_empty():target.set_meta("irish_yielding_recipe",recipe_meta)
	targets.add_child(target)
	var body:CareerLightCarton=target.light_body
	var shape_count:=0;var actual_box:=false
	if is_instance_valid(body):
		shape_count=PhysicsServer3D.body_get_shape_count(body.get_rid())
		for child in body.get_children():
			if child is CollisionShape3D and child.shape is BoxShape3D:actual_box=child.shape.size.is_equal_approx(CareerLightCarton.SIZE)
	ck(label_text,is_instance_valid(body) and not is_instance_valid(target.moving_body) and shape_count==1 and actual_box and absf(body.mass-CareerLightCarton.MASS)<.00001 and body.parked and body.freeze and target.collision_layer==0 and target.collision_mask==0 and target.display_name()=="LIGHT PRODUCE CARTON")
	game.free()
var sampling_rows:Array[Dictionary]=[]
func sample_game_velocity_mirror(actor:RigidBody3D,corrected:bool,step:int)->void:
	# Explicit isolated analogue of the exact production Descent source line.
	# Reads actual actor velocity; only metadata, never pose/force/velocity.
	var actual_velocity:=actor.linear_velocity
	var write:=DescentTarget.MovingProp.enabled() or (corrected and IrishYieldingProp.enabled())
	if write:actor.set_meta("career_pre_impact_v",actual_velocity)
	var sampled:Vector3=actor.get_meta("career_pre_impact_v",Vector3.ZERO)
	sampling_rows.append({"step":step,"actual_frame":Engine.get_physics_frames(),"actor_id":actor.get_instance_id(),"actual_v":v(actual_velocity),"write":write,"meta_present":actor.has_meta("career_pre_impact_v"),"meta_v":v(sampled)})
func _run()->void:
	if OS.get_environment("IRISH_YIELDING_PROP_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("irish-yielding-prop-qa"):
		printerr("isolated disposable user data required");quit(2);return
	var args:=OS.get_cmdline_user_args()
	var recipe:="farm_lath";var tire_id:="child_bike"
	var corrected:bool="--irish-diagnostic-sample-mirror-corrected" in args
	if corrected==("--irish-diagnostic-sample-mirror-baseline" in args):quit(2);return
	for a in args:
		if a.begins_with("--irish-yielding-recipe="):recipe=a.trim_prefix("--irish-yielding-recipe=")
		if a.begins_with("--irish-yielding-tire="):tire_id=a.trim_prefix("--irish-yielding-tire=")
	if not IrishYieldingProp.recipe_allowed(recipe) or tire_id not in ["child_bike","adult_bike"]:quit(2);return
	var expected_enabled:bool=IrishYieldingProp.REVIEW_FLAG in args and IrishYieldingProp.REVIEW_NEGATIVE not in args
	ck("actual native dependent feature default/explicit negative",IrishYieldingProp.enabled()==expected_enabled)
	if not expected_enabled:
		# Actual registered state plus exact production target fallback.
		check_actual_stock_carton("actual disabled metadata retains original finite carton",recipe)
		var inactive_actor:=RigidBody3D.new();root.add_child(inactive_actor)
		sample_game_velocity_mirror(inactive_actor,corrected,0)
		ck("actual stock/negative mirror performs no metadata write",not inactive_actor.has_meta("career_pre_impact_v") and sampling_rows.size()==1 and not sampling_rows[0].write)
		inactive_actor.free()
		var inactive_file:=FileAccess.open("user://irish-yielding-sample-inactive.json",FileAccess.WRITE)
		if inactive_file==null:quit(4);return
		inactive_file.store_string(JSON.stringify({"isolated_not_gameplay":true,"corrected":corrected,"samples":sampling_rows,"checks":checks,"failures":failures}));inactive_file.close()
		print("IRISH_YIELDING_DEFAULT_NEGATIVE %d/%d"%[checks-failures,checks]);quit(0 if failures==0 else 1);return
	check_actual_stock_carton("actual enabled missing metadata keeps original finite carton","")
	check_actual_stock_carton("actual enabled unknown metadata keeps original finite carton","unrecognized_recipe")
	ck("actual exact project Jolt 120 solver Hz",str(ProjectSettings.get_setting("physics/3d/physics_engine"))=="Jolt Physics" and Engine.physics_ticks_per_second==120)
	var world:=Node3D.new();world.name="IsolatedEarlyProps";root.add_child(world)
	var debris:=Node3D.new();world.add_child(debris)
	var floor_body:=StaticBody3D.new();floor_body.collision_layer=1;floor_body.collision_mask=2|4
	var floor_c:=CollisionShape3D.new();var floor_shape:=BoxShape3D.new();floor_shape.size=Vector3(100,1,30);floor_c.shape=floor_shape;floor_body.add_child(floor_c);floor_body.position.y=-.5;world.add_child(floor_body)
	var anchor:=Node3D.new();anchor.position.y=CareerLightCarton.SIZE.y*.5+.015;world.add_child(anchor)
	var body:=SourcePropProbe.new()
	if not body.setup_recipe(recipe):ck("actual source recipe builds",false);quit(3);return
	anchor.add_child(body)
	var c:CollisionShape3D
	for child in body.get_children():
		if child is CollisionShape3D:c=child;break
	var spec:Dictionary=IrishYieldingProp.RECIPES[recipe]
	ck("actual finite authored mass and one real shape",is_instance_valid(c) and absf(body.mass-float(spec.mass))<.00001 and PhysicsServer3D.body_get_shape_count(body.get_rid())==1 and body.inertia.is_finite() and body.inertia.x>0. and body.inertia.y>0. and body.inertia.z>0.)
	ck("actual low source seat and bounded source dimensions",absf(body.position.y-(body.physical_size.y*.5-CareerLightCarton.SIZE.y*.5))<.00001 and body.physical_size.y<=.20+.00001 and body.physical_size.x<=.22+.00001 and body.physical_size.z<=.54)
	if recipe=="loose_field_pebble":ck("exact actual existing licensed rock source, matching convex shape",body.source_visual_hash==IrishYieldingProp.ROCK_SHA and FileAccess.get_sha256(IrishYieldingProp.ROCK_PATH)==IrishYieldingProp.ROCK_SHA and c.shape is ConvexPolygonShape3D)
	# Real source tire mass/dimensions/inertia, no synthetic force. Explicit
	# isolated launch speed uses previous actual child natural impact 7.658m/s.
	var tire_spec:=CareerTireArt.lookup(tire_id)
	var actor:=SourceTireProbe.new();actor.target_body=body;actor.name="ActualIsoTire";actor.mass=tire_spec.mass;actor.inertia=CareerRuntime.ring_inertia(tire_spec);actor.collision_layer=4;actor.collision_mask=1|2;actor.continuous_cd=true;actor.contact_monitor=true;actor.max_contacts_reported=24;actor.freeze=true
	actor.linear_damp=.035;actor.angular_damp=.035
	var pm:=PhysicsMaterial.new();pm.friction=.74;pm.bounce=.23;actor.physics_material_override=pm
	var tire_c:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=tire_spec.radius;cylinder.height=tire_spec.width;tire_c.shape=cylinder;tire_c.rotation.x=PI*.5;actor.add_child(tire_c)
	actor.position=Vector3(-2.0,float(tire_spec.radius)+.015,0);world.add_child(actor)
	body.bind_sources(actor,debris);body.park(false)
	var contacts:Array[Dictionary]=[]
	var actual_enters:Array[Dictionary]=[]
	body.body_entered.connect(func(other:Node)->void:
		if other==actor:actual_enters.append({"frame":Engine.get_physics_frames(),"side":"prop","other_id":other.get_instance_id(),"prop_v":v(body.linear_velocity),"tire_v":v(actor.linear_velocity)}))
	actor.body_entered.connect(func(other:Node)->void:
		if other==body:actual_enters.append({"frame":Engine.get_physics_frames(),"side":"tire","other_id":other.get_instance_id(),"prop_v":v(body.linear_velocity),"tire_v":v(actor.linear_velocity)}))
	body.solver_contact.connect(func(d:Dictionary)->void:
		contacts.append({"direct":d.direct,"actor_id":d.actor.get_instance_id(),"frame":d.actual_physics_frame,"impulse_ns":d.impulse_ns,"relative_energy_j":d.relative_energy_j,"relative_speed":d.relative_speed,"signed_gap_m":d.signed_gap_m,"shape":d.shape_index,"other_shape":d.other_shape_index,"body_before":v(d.body_before),"body_after":v(d.body_after),"body_spin":v(d.body_spin),"incoming":v(d.incoming),"point":v(d.contact),"evidence_type":d.evidence_type}))
	for i in 30:await physics_frame
	var start:=body.global_position
	var initial_actor:=actor.global_position
	var speed:=7.65817308425903
	actor.freeze=false;actor.linear_velocity=Vector3(speed,0,0);actor.angular_velocity=Vector3(0,0,-speed/float(tire_spec.radius))
	sample_game_velocity_mirror(actor,corrected,0)
	var rows:Array[Dictionary]=[]
	var first_hit:=-1
	var actor_at_hit:=Vector3.ZERO
	var max_prop_movement:=0.
	var actor_after_forward:=0.
	for i in 1200:
		await physics_frame
		sample_game_velocity_mirror(actor,corrected,i+1)
		if first_hit<0 and not contacts.is_empty():
			first_hit=i+1;actor_at_hit=actor.global_position
		max_prop_movement=maxf(max_prop_movement,body.global_position.distance_to(start))
		if first_hit>=0 and i+1<=first_hit+120:actor_after_forward=maxf(actor_after_forward,actor.global_position.x-actor_at_hit.x)
		rows.append({"step":i+1,"frame":Engine.get_physics_frames(),"prop_pos":v(body.global_position),"prop_v":v(body.linear_velocity),"prop_spin":v(body.angular_velocity),"actor_pos":v(actor.global_position),"actor_v":v(actor.linear_velocity),"actor_spin":v(actor.angular_velocity),"actual_prop_contacts":body.physical_contact_count})
	ck("actual direct meaningful first solver contact under 10 seconds",first_hit>0 and first_hit<=1200 and not contacts.is_empty() and body.physical_contact_count>0)
	var projection:=0.
	if not contacts.is_empty():
		var q:Dictionary=contacts[0]
		var delta:=Vector3(q.body_after[0]-q.body_before[0],q.body_after[1]-q.body_before[1],q.body_after[2]-q.body_before[2])
		var incoming:=Vector3(q.incoming[0],q.incoming[1],q.incoming[2])
		if incoming.length()>.001:projection=delta.dot(incoming.normalized())
		ck("actual direct recipient and signed real contact, forward momentum",q.direct and q.actor_id==actor.get_instance_id() and q.evidence_type=="solver_manifold" and q.impulse_ns>=.045 and q.signed_gap_m<=.0005 and q.shape>=0 and q.other_shape>=0 and projection>.01)
	else:ck("actual direct recipient and signed real contact, forward momentum",false)
	ck("actual finite low prop displaced intact, no artificial fragments",max_prop_movement>.02 and body.visible and not body.retired and debris.get_child_count()==0 and absf(body.mass-float(spec.mass))<.00001)
	ck("actual tire keeps going after impact, no hard wall",actor_after_forward>.5 and actor.global_position.distance_to(initial_actor)>.5)
	ck("actual isolated source mirror metadata exactly follows measured velocity",sampling_rows.size()==1201 and actor.has_meta("career_pre_impact_v")==corrected)
	var f:=FileAccess.open("user://irish-yielding-contact-diagnostic.json",FileAccess.WRITE)
	if f==null:quit(4);return
	f.store_string(JSON.stringify({"isolated_not_gameplay":true,"sampling_mirror_not_product_route":true,"corrected":corrected,"actual_sampling_rows":sampling_rows,"recipe":recipe,"tire_id":tire_id,"actor_id":actor.get_instance_id(),"actual_mass_kg":body.mass,"actual_size":v(body.physical_size),"actual_tire_mass_kg":actor.mass,"initial_speed_mps":speed,"actual_first_hit_step":first_hit,"actual_prop_start":v(start),"actual_actor_start":v(initial_actor),"actual_actor_at_hit":v(actor_at_hit),"actual_forward_prop_delta_mps":projection,"max_prop_movement_m":max_prop_movement,"actual_tire_forward_first120_after_hit_m":actor_after_forward,"contacts":contacts,"raw_prop_manifolds":body.actual_manifolds,"raw_prop_source_samples":body.actual_source_samples,"raw_tire_manifolds":actor.actual_manifolds,"raw_body_enters":actual_enters,"prop_id":body.get_instance_id(),"rows":rows,"checks":checks,"failures":failures}));f.close()
	print("IRISH_YIELDING_PROP_QA %d/%d"%[checks-failures,checks]);quit(0 if failures==0 else 1)
