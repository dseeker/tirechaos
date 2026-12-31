extends SceneTree
## Actual isolated broader source-material qualification: genuine child/adult
## TireDeformableBody with exact source recipe; no career mode, no scoring,
## no placement inferred from a game run, no automatic live activation.
class ProbeProp:
	extends IrishYieldingProp
	var audit:Array[Dictionary]=[]
	var callback_count:=0
	func _v(p:Vector3)->Array:return [p.x,p.y,p.z]
	func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
		callback_count+=1
		var frame:=Engine.get_physics_frames()
		for i in state.get_contact_count():
			var actor:=state.get_contact_collider_object(i) as RigidBody3D
			if not is_instance_valid(actor) or actor!=source:continue
			var imp:=state.get_contact_impulse(i)
			var p:=state.get_contact_local_position(i)
			var other:=state.get_contact_collider_position(i)
			var n:=state.get_contact_local_normal(i)
			var incoming:Vector3=actor.get_meta("career_pre_impact_v",prior_source_velocity)
			var relative:=incoming-prev_v
			var gap:=n.dot(p-other)
			var age:=frame-int(last_actor_ticks.get(actor.get_instance_id(),-999))
			var reason:="eligible_individual"
			if parked or retired:reason="parked_or_retired"
			elif not _is_actor(actor):reason="not_actor"
			elif not imp.is_finite() or imp.length()<.045:reason="impulse"
			elif age<12:reason="recent_actor"
			elif not p.is_finite() or not other.is_finite() or not n.is_finite() or absf(n.length()-1.)>.001:reason="invalid_manifold"
			elif gap>.0005:reason="signed_gap"
			elif not incoming.is_finite() or relative.length()<1.2:reason="relative_speed"
			audit.append({"ordinal":audit.size()+1,"side":"prop","callback":callback_count,"frame":frame,"index":i,"direct_source":actor==source,
				"actor_id":actor.get_instance_id(),"source_id":source.get_instance_id(),"own_shape":state.get_contact_local_shape(i),"other_shape":state.get_contact_collider_shape(i),
				"point":_v(p),"other_point":_v(other),"normal":_v(n),"impulse":_v(imp),"impulse_ns":imp.length(),"signed_gap_m":gap,"normal_length":n.length(),
				"actual_state_velocity":_v(state.linear_velocity),"actual_previous_prop_velocity":_v(prev_v),"actual_incoming_meta":_v(incoming),"actual_relative_speed_mps":relative.length(),"actor_age":age,"source_filter_reason":reason,
				"actual_prop_pose":_v(state.transform.origin),"actual_actor_pose":_v(actor.global_position)})
		# Original exact source callback; no force, transform or scoring writes.
		super._integrate_forces(state)

class ProbeTire:
	extends TireDeformableBody
	var audit:Array[Dictionary]=[]
	var target:IrishYieldingProp
	var callback_count:=0
	func _v(p:Vector3)->Array:return [p.x,p.y,p.z]
	func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
		callback_count+=1
		var frame:=Engine.get_physics_frames()
		for i in state.get_contact_count():
			var other_body:=state.get_contact_collider_object(i)
			if not is_instance_valid(target) or other_body!=target:continue
			var imp:=state.get_contact_impulse(i)
			var p:=state.get_contact_local_position(i)
			var other:=state.get_contact_collider_position(i)
			var n:=state.get_contact_local_normal(i)
			audit.append({"ordinal":audit.size()+1,"side":"tire","callback":callback_count,"frame":frame,"index":i,"direct_prop":other_body==target,"actor_id":get_instance_id(),"prop_id":target.get_instance_id(),"own_shape":state.get_contact_local_shape(i),"other_shape":state.get_contact_collider_shape(i),
				"point":_v(p),"other_point":_v(other),"normal":_v(n),"impulse":_v(imp),"impulse_ns":imp.length(),"signed_gap_m":n.dot(p-other),"normal_length":n.length(),
				"actual_state_velocity":_v(state.linear_velocity),"actual_previous_tire_velocity":_v(snow_previous_velocity),"actual_incoming_meta":_v(Vector3(get_meta("career_pre_impact_v",snow_previous_velocity))),"actual_tire_pose":_v(state.transform.origin),"actual_prop_pose":_v(target.global_position)})
		# Same actual source tire solver telemetry/deformation callback.
		super._integrate_forces(state)

var checks:=0
var failures:=0
func _initialize()->void:call_deferred("_run")
func ck(label:String,ok:bool)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func v(x:Vector3)->Array[float]:return [x.x,x.y,x.z]
func _run()->void:
	if OS.get_environment("IRISH_YIELDING_PROP_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("irish-yielding-prop-qa"):
		printerr("isolated disposable user data required");quit(2);return
	var args:=OS.get_cmdline_user_args()
	var recipe:="farm_lath";var tire_id:="child_bike";var speed_label:="mid"
	const SourceProps=preload("res://scripts/irish_starter_source_props.gd")
	for a in args:
		if a.begins_with("--irish-yielding-recipe="):recipe=a.trim_prefix("--irish-yielding-recipe=")
		if a.begins_with("--irish-yielding-tire="):tire_id=a.trim_prefix("--irish-yielding-tire=")
		if a.begins_with("--irish-yielding-speed="):speed_label=a.trim_prefix("--irish-yielding-speed=")
	if not IrishYieldingProp.recipe_allowed(recipe) or tire_id not in ["child_bike","adult_bike"] or speed_label not in ["low","mid","default"]:quit(2);return
	var expected_enabled:bool=IrishYieldingProp.REVIEW_FLAG in args and IrishYieldingProp.REVIEW_NEGATIVE not in args
	ck("actual native dependent feature default/explicit negative",IrishYieldingProp.enabled()==expected_enabled)
	if not expected_enabled:
		# This is a direct actual predicate proof only. No unrequested
		# source recipe instantiated while ordinary/negative profile active.
		print("IRISH_YIELDING_DEFAULT_NEGATIVE %d/%d"%[checks-failures,checks]);quit(0 if failures==0 else 1);return
	ck("actual exact project Jolt 120 solver Hz",str(ProjectSettings.get_setting("physics/3d/physics_engine"))=="Jolt Physics" and Engine.physics_ticks_per_second==120)
	var world:=Node3D.new();world.name="IsolatedEarlyProps";root.add_child(world)
	var debris:=Node3D.new();world.add_child(debris)
	var floor_body:=StaticBody3D.new();floor_body.collision_layer=1;floor_body.collision_mask=2|4
	var floor_c:=CollisionShape3D.new();var floor_shape:=BoxShape3D.new();floor_shape.size=Vector3(100,1,30);floor_c.shape=floor_shape;floor_body.add_child(floor_c);floor_body.position.y=-.5;world.add_child(floor_body)
	var anchor:=Node3D.new();anchor.position.y=CareerLightCarton.SIZE.y*.5+.015;world.add_child(anchor)
	var audit:Array[Dictionary]=[]
	var body:=ProbeProp.new();body.audit=audit
	if not body.setup_recipe(recipe):ck("actual source recipe builds",false);quit(3);return
	anchor.add_child(body)
	var c:CollisionShape3D
	for child in body.get_children():
		if child is CollisionShape3D:c=child;break
	var spec:Dictionary=IrishYieldingProp.RECIPES.get(recipe,SourceProps.RECIPES.get(recipe,{}))
	ck("actual finite authored mass and one real shape",is_instance_valid(c) and absf(body.mass-float(spec.mass))<.00001 and PhysicsServer3D.body_get_shape_count(body.get_rid())==1 and body.inertia.is_finite() and body.inertia.x>0. and body.inertia.y>0. and body.inertia.z>0.)
	ck("actual low source seat and bounded source dimensions",absf(body.position.y-(body.physical_size.y*.5-CareerLightCarton.SIZE.y*.5))<.00001 and (body.physical_size-Vector3(spec.size)).length()<=.003 and body.physical_size.y<=.22)
	if recipe=="loose_field_pebble":ck("exact actual existing licensed rock source, matching convex shape",body.source_visual_hash==IrishYieldingProp.ROCK_SHA and FileAccess.get_sha256(IrishYieldingProp.ROCK_PATH)==IrishYieldingProp.ROCK_SHA and c.shape is ConvexPolygonShape3D)
	if SourceProps.RECIPES.has(recipe):
		var path:String=SourceProps.BASE+spec.model+"/"+spec.model+"_lod1.glb"
		ck("exact actual licensed source model and matching shape",body.source_visual_hash==spec.sha and FileAccess.get_sha256(path)==spec.sha and (c.shape is SphereShape3D if recipe=="football" else c.shape is ConvexPolygonShape3D))
	# Real source tire mass/dimensions/inertia, no synthetic force. Explicit
	# isolated launch speed uses previous actual child natural impact 7.658m/s.
	var runtime:=CareerRuntime.new();runtime.selected_id=tire_id
	var tire_spec:=runtime.stock_spec()
	var actor:=ProbeTire.new();actor.audit=audit;actor.target=body;actor.deformation.configure(tire_spec,0);actor.name="ActualIsoTire";actor.mass=tire_spec.mass;actor.inertia=CareerRuntime.ring_inertia(tire_spec);actor.collision_layer=4;actor.collision_mask=1|2|8;actor.continuous_cd=true;actor.contact_monitor=true;actor.max_contacts_reported=24;actor.freeze=true
	actor.linear_damp=float(tire_spec.linear_damp);actor.angular_damp=float(tire_spec.angular_damp)
	var pm:=PhysicsMaterial.new();pm.friction=float(tire_spec.friction);pm.bounce=float(tire_spec.bounce);actor.physics_material_override=pm
	var tire_c:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=tire_spec.radius;cylinder.height=tire_spec.width;tire_c.shape=cylinder;tire_c.rotation.x=PI*.5;actor.add_child(tire_c)
	actor.position=Vector3(-2.0,float(tire_spec.radius)+.015,0);world.add_child(actor)
	body.bind_sources(actor,debris);body.park(false)
	var contacts:Array[Dictionary]=[]
	body.solver_contact.connect(func(d:Dictionary)->void:
		contacts.append({"direct":d.direct,"actor_id":d.actor.get_instance_id(),"frame":d.actual_physics_frame,"impulse_ns":d.impulse_ns,"relative_energy_j":d.relative_energy_j,"relative_speed":d.relative_speed,"signed_gap_m":d.signed_gap_m,"shape":d.shape_index,"other_shape":d.other_shape_index,"body_before":v(d.body_before),"body_after":v(d.body_after),"body_spin":v(d.body_spin),"incoming":v(d.incoming),"point":v(d.contact),"evidence_type":d.evidence_type}))
	for i in 30:await physics_frame
	var start:=body.global_position
	var initial_actor:=actor.global_position
	var speed:float={"low":4.,"mid":7.65817308425903,"default":12.}[speed_label]
	var bracket:=CareerLaunchProfile.speed_range(tire_spec)
	ck("actual source tire launch bracket includes this predeclared speed",speed>=bracket.x and speed<=bracket.y)
	if failures>0:quit(3);return
	actor.freeze=false;actor.linear_velocity=Vector3(speed,0,0);actor.angular_velocity=Vector3(0,0,-speed/float(tire_spec.radius))
	actor.set_meta("career_pre_impact_v",actor.linear_velocity)
	var rows:Array[Dictionary]=[]
	var first_hit:=-1
	var actor_at_hit:=Vector3.ZERO
	var max_prop_movement:=0.
	var actor_after_forward:=0.
	for i in 1200:
		await physics_frame
		actor.set_meta("career_pre_impact_v",actor.linear_velocity)
		if first_hit<0 and not contacts.is_empty():
			first_hit=i+1;actor_at_hit=actor.global_position
		max_prop_movement=maxf(max_prop_movement,body.global_position.distance_to(start))
		if first_hit>=0 and i+1<=first_hit+120:actor_after_forward=maxf(actor_after_forward,actor.global_position.x-actor_at_hit.x)
		rows.append({"step":i+1,"frame":Engine.get_physics_frames(),"prop_pos":v(body.global_position),"prop_v":v(body.linear_velocity),"prop_spin":v(body.angular_velocity),"actor_pos":v(actor.global_position),"actor_v":v(actor.linear_velocity),"actor_spin":v(actor.angular_velocity),"actual_prop_contacts":body.physical_contact_count})
	var direct_contact:bool=first_hit>0 and first_hit<=1200 and not contacts.is_empty() and body.physical_contact_count>0
	var direct_witness:=false
	var projection:=0.
	if not contacts.is_empty():
		var q:Dictionary=contacts[0]
		var delta:=Vector3(q.body_after[0]-q.body_before[0],q.body_after[1]-q.body_before[1],q.body_after[2]-q.body_before[2])
		var incoming:=Vector3(q.incoming[0],q.incoming[1],q.incoming[2])
		if incoming.length()>.001:projection=delta.dot(incoming.normalized())
		direct_witness=q.direct and q.actor_id==actor.get_instance_id() and q.evidence_type=="solver_manifold" and q.impulse_ns>=.045 and q.signed_gap_m<=.0005 and q.shape>=0 and q.other_shape>=0 and projection>.01
	var intact:bool=max_prop_movement>.02 and body.visible and not body.retired and debris.get_child_count()==0 and absf(body.mass-float(spec.mass))<.00001
	var continued:bool=actor_after_forward>.5 and actor.global_position.distance_to(initial_actor)>.5
	var qualified:bool=direct_contact and direct_witness and intact and continued
	ck("finite actual body and 1200 genuine solver samples",rows.size()==1200 and body.global_position.is_finite() and actor.global_position.is_finite() and body.linear_velocity.is_finite() and actor.linear_velocity.is_finite())
	var f:=FileAccess.open("user://irish-yard-forensic-witness.json",FileAccess.WRITE)
	if f==null:quit(4);return
	f.store_string(JSON.stringify({"isolated_not_gameplay":true,"recipe":recipe,"tire_id":tire_id,"speed_label":speed_label,"material_role":body.material_role,"source_hash":body.source_visual_hash,"actual_direct_contact":direct_contact,"actual_direct_signed_witness":direct_witness,"actual_intact_displacement":intact,"actual_continued":continued,"actual_qualified":qualified,"actor_id":actor.get_instance_id(),"actual_mass_kg":body.mass,"actual_size":v(body.physical_size),"actual_tire_mass_kg":actor.mass,"actual_actor_inherits_source":actor is TireDeformableBody,"actual_prop_inherits_source":body is IrishYieldingProp,"actual_prop_callbacks":body.callback_count,"actual_tire_callbacks":actor.callback_count,"actual_two_sided_raw_manifolds":audit,"actual_deformation_radius":actor.deformation.radius,"actual_tire_radius":tire_spec.radius,"actual_tire_width":tire_spec.width,"actual_tire_inertia":v(actor.inertia),"initial_speed_mps":speed,"actual_first_hit_step":first_hit,"actual_prop_start":v(start),"actual_actor_start":v(initial_actor),"actual_actor_at_hit":v(actor_at_hit),"actual_forward_prop_delta_mps":projection,"max_prop_movement_m":max_prop_movement,"actual_tire_forward_first120_after_hit_m":actor_after_forward,"contacts":contacts,"rows":rows,"checks":checks,"failures":failures}));f.close()
	print("IRISH_YARD_FORENSIC_QA %d/%d qualified=%s"%[checks-failures,checks,str(qualified)]);quit(0 if failures==0 else 1)
