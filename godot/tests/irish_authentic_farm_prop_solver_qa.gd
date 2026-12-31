extends SceneTree
## Actual isolated broader source-material qualification: genuine child/adult
## TireDeformableBody with exact source recipe; no career mode, no scoring,
## no placement inferred from a game run, no automatic live activation.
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
	var recipe:="orchard_apple";var tire_id:="child_bike";var speed_label:="mid"
	const SourceProps=preload("res://scripts/irish_starter_source_props.gd")
	for a in args:
		if a.begins_with("--irish-yielding-recipe="):recipe=a.trim_prefix("--irish-yielding-recipe=")
		if a.begins_with("--irish-yielding-tire="):tire_id=a.trim_prefix("--irish-yielding-tire=")
		if a.begins_with("--irish-yielding-speed="):speed_label=a.trim_prefix("--irish-yielding-speed=")
	if recipe not in ["orchard_apple","empty_pail","galvanized_bucket"] or tire_id not in ["child_bike","adult_bike"] or speed_label not in ["low","mid","default"]:quit(2);return
	var expect_art:bool="--irish-authentic-farm-props-art-review" in args and "--no-irish-authentic-farm-props-art-review" not in args
	var expect_bucket:bool="--irish-galvanized-bucket-review" in args and "--no-irish-galvanized-bucket-review" not in args
	ck("actual independent art and bucket feature readback",IrishAuthenticFarmProps.art_enabled()==expect_art and IrishAuthenticFarmProps.bucket_enabled()==expect_bucket)
	if recipe=="galvanized_bucket" and not expect_bucket:
		ck("unqualified real bucket cannot instantiate by ordinary or negative profile",not IrishYieldingProp.recipe_allowed(recipe))
		print("IRISH_AUTHENTIC_RECIPE_BLOCK %d/%d"%[checks-failures,checks]);quit(0 if failures==0 else 1);return
	ck("actual requested recipe available",IrishYieldingProp.recipe_allowed(recipe))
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
	var body:=IrishYieldingProp.new()
	if not body.setup_recipe(recipe):ck("actual source recipe builds",false);quit(3);return
	anchor.add_child(body)
	var c:CollisionShape3D
	for child in body.get_children():
		if child is CollisionShape3D:c=child;break
	var spec:Dictionary=IrishYieldingProp.RECIPES.get(recipe,SourceProps.RECIPES.get(recipe,{}))
	ck("actual finite authored mass and one real shape",is_instance_valid(c) and absf(body.mass-float(spec.mass))<.00001 and PhysicsServer3D.body_get_shape_count(body.get_rid())==1 and body.inertia.is_finite() and body.inertia.x>0. and body.inertia.y>0. and body.inertia.z>0.)
	ck("actual low source seat and bounded source dimensions",absf(body.position.y-(body.physical_size.y*.5-CareerLightCarton.SIZE.y*.5))<.00001 and (body.physical_size-Vector3(spec.size)).length()<=.003 and body.physical_size.y<=(.338 if recipe=="galvanized_bucket" else .22))
	if recipe=="loose_field_pebble":ck("exact actual existing licensed rock source, matching convex shape",body.source_visual_hash==IrishYieldingProp.ROCK_SHA and FileAccess.get_sha256(IrishYieldingProp.ROCK_PATH)==IrishYieldingProp.ROCK_SHA and c.shape is ConvexPolygonShape3D)
	if SourceProps.RECIPES.has(recipe):
		var path:String=(IrishAuthenticFarmProps.BASE if recipe=="galvanized_bucket" else SourceProps.BASE)+spec.model+"/"+spec.model+"_lod1.glb"
		ck("exact actual licensed source model and matching shape",body.source_visual_hash==spec.sha and FileAccess.get_sha256(path)==spec.sha and (c.shape is SphereShape3D if recipe=="football" else c.shape is ConvexPolygonShape3D))
	var shape_data:Dictionary={"class":c.shape.get_class()}
	if c.shape is SphereShape3D:shape_data["radius"]=c.shape.radius
	elif c.shape is ConvexPolygonShape3D:
		var points:Array=[]
		for point in c.shape.points:points.append(v(point))
		shape_data["points"]=points
	elif c.shape is CylinderShape3D:shape_data["radius"]=c.shape.radius;shape_data["height"]=c.shape.height
	else:ck("known actual shape class",false)
	var physical:Dictionary={"shape":shape_data,"shape_pos":v(c.position),"shape_rotation":v(c.rotation),"shape_scale":v(c.scale),"mass":body.mass,"inertia":v(body.inertia),"center":v(body.center_of_mass),"friction":body.physics_material_override.friction,"bounce":body.physics_material_override.bounce,"layer":body.collision_layer,"mask":body.collision_mask,"material_role":body.material_role,"size":v(body.physical_size),"body_pos":v(body.global_position)}
	var apple_node:=body.get_node_or_null("AuthenticRedAppleSource") as Node3D
	var visuals:Array=[]
	for n in body.find_children("*","MeshInstance3D",true,false):
		var m:=n as MeshInstance3D
		if m.material_override is StandardMaterial3D:
			var mat:=m.material_override as StandardMaterial3D
			visuals.append({"color":mat.albedo_color.to_html(false),"roughness":mat.roughness})
	if recipe=="orchard_apple":
		ck("actual apple art source and unit scale",is_instance_valid(apple_node)==expect_art and (not expect_art or (apple_node.scale==Vector3.ONE and body.source_visual_hash==IrishAuthenticFarmProps.APPLE_SHA and FileAccess.get_sha256(IrishAuthenticFarmProps.BASE+"red-apple/red-apple_lod1.glb")==IrishAuthenticFarmProps.APPLE_SHA)))
	if recipe=="empty_pail":
		var muted:=false
		for mat in visuals:
			if mat.color=="59654f" and absf(mat.roughness-.74)<.00001:muted=true
		ck("actual pail muted plastic art and original role",muted==expect_art and body.material_role=="plastic")
	# Real source tire mass/dimensions/inertia, no synthetic force. Explicit
	# isolated launch speed uses previous actual child natural impact 7.658m/s.
	var runtime:=CareerRuntime.new();runtime.selected_id=tire_id
	var tire_spec:=runtime.stock_spec()
	var actor:=TireDeformableBody.new();actor.deformation.configure(tire_spec,0);actor.name="ActualIsoTire";actor.mass=tire_spec.mass;actor.inertia=CareerRuntime.ring_inertia(tire_spec);actor.collision_layer=4;actor.collision_mask=1|2|8;actor.continuous_cd=true;actor.contact_monitor=true;actor.max_contacts_reported=24;actor.freeze=true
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
	var f:=FileAccess.open("user://irish-yielding-prop-witness.json",FileAccess.WRITE)
	if f==null:quit(4);return
	f.store_string(JSON.stringify({"isolated_not_gameplay":true,"recipe":recipe,"tire_id":tire_id,"speed_label":speed_label,"material_role":body.material_role,"source_hash":body.source_visual_hash,"actual_art":expect_art,"actual_bucket":expect_bucket,"actual_physical":physical,"actual_visuals":visuals,"actual_direct_contact":direct_contact,"actual_direct_signed_witness":direct_witness,"actual_intact_displacement":intact,"actual_continued":continued,"actual_qualified":qualified,"actor_id":actor.get_instance_id(),"actual_mass_kg":body.mass,"actual_size":v(body.physical_size),"actual_tire_mass_kg":actor.mass,"actual_actor_class":actor.get_script().resource_path,"actual_deformation_radius":actor.deformation.radius,"actual_tire_radius":tire_spec.radius,"actual_tire_width":tire_spec.width,"actual_tire_inertia":v(actor.inertia),"initial_speed_mps":speed,"actual_first_hit_step":first_hit,"actual_prop_start":v(start),"actual_actor_start":v(initial_actor),"actual_actor_at_hit":v(actor_at_hit),"actual_forward_prop_delta_mps":projection,"max_prop_movement_m":max_prop_movement,"actual_tire_forward_first120_after_hit_m":actor_after_forward,"contacts":contacts,"rows":rows,"checks":checks,"failures":failures}));f.close()
	print("IRISH_AUTHENTIC_FARM_PROP_QA %d/%d qualified=%s"%[checks-failures,checks,str(qualified)]);quit(0 if failures==0 else 1)
