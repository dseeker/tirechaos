extends SceneTree
## Actual Jolt solver contact and ray witnesses. Controlled laboratory entry,
## not a natural career route; no fabricated contact or damage injection.
const Prop=preload("res://scripts/career_movable_prop.gd")
const Art=preload("res://scripts/career_tire_art.gd")
const Runtime=preload("res://scripts/career_runtime.gd")
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:fails+=1
	print(("PASS " if ok else "FAIL ")+label)
func ray_radius(host:Node3D,p:CareerMovableProp,a:float,y:float)->float:
	var outward:=Vector3(cos(a),0,sin(a));var center:=Vector3(0,y,0)
	var q:=PhysicsRayQueryParameters3D.create(p.to_global(center+outward*1.2),p.to_global(center),2)
	var hit:=host.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.get("collider")!=p:return -1.
	return p.to_local(hit.position).dot(outward)
func snapshot(data:Dictionary)->Dictionary:
	var result:Dictionary={}
	for name in ["impulse_ns","relative_energy_j","relative_speed","contact","local_contact","body_before","body_after","body_spin","pose"]:
		result[name]=str(data[name])
	return result
func strike(host:Node3D,p:CareerMovableProp,debris:Node3D,id:String,outward:Vector3,speed:float,y:float)->RigidBody3D:
	var spec:=Art.lookup(id)
	var tire:=RigidBody3D.new();tire.mass=spec.mass;tire.inertia=Runtime.ring_inertia(spec)
	tire.gravity_scale=0;tire.linear_damp=0;tire.angular_damp=0;tire.continuous_cd=true
	tire.collision_layer=4;tire.collision_mask=2
	var c:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=spec.radius;cylinder.height=spec.width;c.shape=cylinder;c.rotation.x=PI*.5;tire.add_child(c)
	# Outward in the actual barrel frame, relative closing velocity from
	# observed moving body. Initial position and velocity only for test tire.
	var direction:Vector3=(p.global_basis*outward).normalized()
	tire.position=p.to_global(outward*(float(spec.radius)+.75)+Vector3(0,y,0))
	# Wheel axis horizontal and perpendicular to the actual approach.
	var axis:=Vector3.UP.cross(direction).normalized()
	if axis.length_squared()>.99:tire.basis=Basis(axis.cross(Vector3.UP).normalized(),Vector3.UP,axis)
	host.add_child(tire)
	p.bind_sources(tire,debris)
	tire.linear_velocity=p.linear_velocity-direction*speed
	tire.angular_velocity=tire.global_basis.z*(-speed/float(spec.radius))
	return tire
func wait_contact(contacts:Array[Dictionary],count:int)->bool:
	for i in 200:
		await physics_frame
		if contacts.size()>count:return true
	return false
func check_shapes(p:CareerMovableProp)->bool:
	if p.plastic_shapes.size()!=8:return false
	for c in p.plastic_shapes:
		if c.shape is ConvexPolygonShape3D:
			for v in c.shape.points:
				if Vector2(v.x,v.z).length()>.420001 or absf(v.y+c.position.y)>.500001:return false
		elif c.shape is CylinderShape3D:
			if not is_equal_approx(c.shape.radius,.42) or absf(c.position.y)+c.shape.height*.5>.500001:return false
		else:return false
	return p.plastic_clipped_bands>0 and p.plastic_clipped_bands<=8
func support_energy(p:CareerMovableProp,ground_y:float)->float:
	var local_spin:=p.global_basis.inverse()*p.angular_velocity
	return .5*p.mass*p.linear_velocity.length_squared()+.5*local_spin.dot(p.inertia*local_spin)+p.mass*9.82*(p.global_position.y-ground_y)
func physical_ground_support(host:Node3D,p:CareerMovableProp)->bool:
	# Introduce a real test floor below the already displaced body, safely
	# outside its original collision envelope, and ordinary gravity. No
	# resetting a body transform, velocity, inertia or damage is allowed.
	var floor_y:=p.global_position.y-.72
	var floor:=StaticBody3D.new();floor.collision_layer=1;floor.collision_mask=2
	var box:=BoxShape3D.new();box.size=Vector3(180,1,180)
	var c:=CollisionShape3D.new();c.shape=box;floor.add_child(c)
	floor.position=Vector3(p.position.x,floor_y-.5,p.position.z);host.add_child(floor)
	p.gravity_scale=1.
	var initial:=support_energy(p,floor_y);var peak:=initial;var min_height:=INF;var contacts:=0
	for i in 720:
		await physics_frame
		if not p.global_position.is_finite() or not p.linear_velocity.is_finite() or not p.angular_velocity.is_finite():return false
		peak=maxf(peak,support_energy(p,floor_y))
		min_height=minf(min_height,p.global_position.y-floor_y)
		if p.get_colliding_bodies().has(floor):contacts+=1
	print("ACTUAL DENTED GROUND SUPPORT ",JSON.stringify({"contact_ticks":contacts,"min_center_clearance_m":min_height,"initial_energy_j":initial,"peak_energy_j":peak,"final_speed_mps":p.linear_velocity.length(),"final_spin":p.angular_velocity.length()}))
	return contacts>100 and min_height>.25 and peak<=initial*1.04+1.
func run()->void:
	var args:=OS.get_cmdline_user_args()
	var expected:=Prop.PLASTIC_FLAG in args and Prop.PLASTIC_NEGATIVE not in args
	check(str(ProjectSettings.get_setting("physics/3d/physics_engine"))=="Jolt Physics","actual Jolt backend")
	check(Prop.plastic_enabled()==expected and Prop.use_for_kind(1)==(expected or Prop.enabled()) and Prop.use_for_kind(0)==Prop.enabled() and not Prop.use_for_kind(2) and not Prop.use_for_kind(3),"barrel-only option and explicit negative preserve ordinary crates and wildlife")
	var integrated:Script=load("res://scripts/descent.gd")
	check(integrated!=null and integrated.can_instantiate(),"production descent source compiles")
	var host:=Node3D.new();root.add_child(host)
	var debris:=Node3D.new();host.add_child(debris)
	var p:=Prop.new();p.setup(true,StandardMaterial3D.new());host.add_child(p)
	p.gravity_scale=0.;p.linear_damp=0.;p.angular_damp=0.
	p.park(false)
	var initial_mass:=p.mass;var initial_inertia:=p.inertia
	var original_mesh:PackedVector3Array=p.shell.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var ledger:=CareerHitLedger.new();ledger.begin_launch()
	var contacts:Array[Dictionary]=[];var first_witness:Dictionary={}
	p.solver_contact.connect(func(data:Dictionary):
		contacts.append(data.duplicate())
		if contacts.size()==1:first_witness.merge(snapshot(data))
		ledger.hit("actual-steel-drum","DISPLACED TARGET",data.relative_speed,data.impulse_ns,contacts.size())
	)
	await physics_frame
	var before_ray:=ray_radius(host,p,PI,.04)
	check(absf(before_ray-.42)<.004 and p.plastic_revision==0 and p.get_child(0) is CollisionShape3D and p.get_child(0).shape is CylinderShape3D,"original exact cylinder/ray before first impact")
	var t:=strike(host,p,debris,"child_bike",Vector3.LEFT,13.,.04)
	check(await wait_contact(contacts,0),"actual first tire/body solver manifold")
	if contacts.is_empty():quit(1);return
	t.queue_free();p.bind_sources(null,debris)
	for i in 3:await physics_frame
	print("FIRST_PHYSICAL_WITNESS ",JSON.stringify(first_witness))
	var d:=p.dents[0] if not p.dents.is_empty() else {}
	check(not d.is_empty() and p.position.length()>.001 and not p.retired and debris.get_child_count()==0 and p.shell.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]!=original_mesh,"real first impact moves intact barrel and leaves persistent mesh dent")
	if d.is_empty():quit(1);return
	var a:=float(d.angle);var y:=float(d.y);var depth:=float(d.depth)
	var dented:=ray_radius(host,p,a,y);var opposite:=ray_radius(host,p,a+PI,y);var rim:=ray_radius(host,p,a,.47)
	var stable:Dictionary={"depth":depth,"dented_radius":dented,"opposite_radius":opposite,"rim_radius":rim,"revision":p.plastic_revision,"bands":p.plastic_clipped_bands,"mass":p.mass,"inertia":str(p.inertia),"point":str(contacts[0].local_contact),"normal_impulse":contacts[0].get("plastic_normal_impulse_ns",0.),"normal_energy_estimate":contacts[0].get("plastic_normal_energy_estimate_j",0.)}
	print("FIRST_DENT ",JSON.stringify(stable))
	if expected:
		check(p.plastic_revision>0 and check_shapes(p) and p.plastic_state_preserved and p.mass==initial_mass and p.inertia==initial_inertia,"deferred bounded collider replacement preserves immediate pose/momentum properties")
		check(dented>=.30 and dented<.414 and absf(opposite-.42)<.006 and absf(rim-.42)<.006,"actual Jolt ray hits inward support; opposite face and protected rim stay original")
		check(contacts[0].plastic_normal_impulse_ns>0.0 and contacts[0].plastic_normal_impulse_ns<=contacts[0].impulse_ns+.0001 and contacts[0].plastic_normal_energy_estimate_j>0.0 and contacts[0].plastic_normal_energy_estimate_j<=contacts[0].relative_energy_j+.0001,"actual radial impulse and bounded estimate rather than fabricated material work")
	else:check(p.plastic_revision==0 and absf(dented-.42)<.004 and absf(opposite-.42)<.004 and absf(rim-.42)<.004,"legacy remains exact cylinder through visual dent")
	# Strike the still-moving actual barrel from the opposite side. No
	# resetting of its transform, velocity, damage or score is permitted.
	var count:=contacts.size();var prior_count:=p.dents.size();var prior_revision:=p.plastic_revision
	var second_out:=Vector3(-cos(a),0,-sin(a));var t2:=strike(host,p,debris,"heavy_truck",second_out,10.,y)
	check(await wait_contact(contacts,count),"actual second solver contact on same displaced body")
	if contacts.size()<=count:quit(1);return
	t2.queue_free();p.bind_sources(null,debris)
	for i in 3:await physics_frame
	check(p.dents.size()>prior_count and p.dents[0].depth>=depth and not p.retired and debris.get_child_count()==0 and ledger.hits.size()==1,"persistent separate second dent, no shattering or duplicate reward")
	if expected:
		check(p.plastic_revision>prior_revision and check_shapes(p) and p.plastic_state_preserved and p.mass==initial_mass and p.inertia==initial_inertia,"second actual impact updates bounded contact shapes without artificial velocity/mass/inertia")
		var d2:Dictionary=p.dents[-1]
		var r1:=ray_radius(host,p,a,y);var r2:=ray_radius(host,p,float(d2.angle),float(d2.y))
		print("SECOND_DENT ",JSON.stringify({"old_radius":r1,"new_radius":r2,"depth2":d2.depth,"revision":p.plastic_revision,"dents":p.dents.size(),"body_motion":p.position.length(),"score_ids":ledger.hits.size(),"impulse":contacts[count].impulse_ns,"normal_impulse":contacts[count].plastic_normal_impulse_ns}))
		check(r1<.414 and r2<.414 and r1>=.30 and r2>=.30,"actual Jolt rays hit two retained physical dents")
		var supported:=0
		for k in range(1,8):
			for offset in [-.001,0.,.001]:
				for angle in [a,a+PI*.5,float(d2.angle),a-PI*.5]:
					var rr:=ray_radius(host,p,angle,-.5+float(k)/8.+float(offset))
					if rr>=.30 and rr<=.424:supported+=1
					else:print("SEAM MISS ",k," offset=",offset," angle=",angle," hit_radius=",rr)
		check(supported==84,"actual 84 Jolt rays across every band seam find continuous bounded contact support")
	else:check(p.plastic_revision==0 and absf(ray_radius(host,p,a,y)-.42)<.004,"legacy no collider change after second actual contact")
	check(await physical_ground_support(host,p),"actual post-dent ground contact remains supported and bounded without added kinetic energy")
	host.queue_free();await process_frame
	print("PLASTIC_BARREL_QA ",checks-fails,"/",checks," failures=",fails)
	quit(0 if fails==0 else 1)
