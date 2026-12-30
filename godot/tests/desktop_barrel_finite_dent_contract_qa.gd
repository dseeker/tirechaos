extends SceneTree
## Actual isolated finite steel barrel collision-aware first dent.
## Production CareerMovableProp unchanged. No gameplay or soft-body claim.
const R:=CareerMovableProp.BARREL_RADIUS
const HEIGHT:=CareerMovableProp.BARREL_HEIGHT
const MASS:=CareerMovableProp.BARREL_MASS
const SECTORS:=12
const SLABS:=4
const EXISTING_VISUAL_OFFSET:=.014
var checks:=0
var failures:=0
var rows:Array[Dictionary]=[]
class ProbeBarrel extends CareerMovableProp:
	var actual:Dictionary={}
	var contacts:Array[Dictionary]=[]
	func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
		var frame:=Engine.get_physics_frames()
		var enabled_shapes:=0
		for owner in get_shape_owners():
			if not is_shape_owner_disabled(owner):enabled_shapes+=shape_owner_get_shape_count(owner)
		actual={"frame":frame,"enabled_shapes":enabled_shapes,"com":state.center_of_mass_local,"inv_inertia":state.inverse_inertia,"inv_mass":state.inverse_mass,"position":state.transform.origin,"basis":state.transform.basis,"v":state.linear_velocity,"w":state.angular_velocity,"gravity":state.total_gravity,"contacts":state.get_contact_count()}
		for i in state.get_contact_count():
			var actor:=state.get_contact_collider_object(i) as RigidBody3D
			if not is_instance_valid(actor):continue
			var imp:=state.get_contact_impulse(i);var p:=state.get_contact_local_position(i)
			var n:=state.get_contact_local_normal(i);var other:=state.get_contact_collider_position(i)
			var index:=state.get_contact_local_shape(i)
			contacts.append({"frame":frame,"actor_id":actor.get_instance_id(),"impulse":[imp.x,imp.y,imp.z],"point":[p.x,p.y,p.z],"normal":[n.x,n.y,n.z],"signed_gap":n.dot(p-other),"local_shape":index,"shape_owner":shape_find_owner(index),"other_shape":state.get_contact_collider_shape(i)})
		super._integrate_forces(state)
func _initialize()->void:call_deferred("_run")
func ck(label:String,ok:bool)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func v(x:Vector3)->Array[float]:return [x.x,x.y,x.z]
func basis_array(x:Basis)->Array:return [v(x.x),v(x.y),v(x.z)]
func snap(body:ProbeBarrel)->Dictionary:
	var owners:Array=[]
	var active_count:=0;var total_count:=0
	for id in body.get_shape_owners():
		var count:=body.shape_owner_get_shape_count(id);var disabled:=body.is_shape_owner_disabled(id)
		owners.append({"id":id,"count":count,"disabled":disabled})
		total_count+=count
		if not disabled:active_count+=count
	var p:Vector3=PhysicsServer3D.body_get_state(body.get_rid(),PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
	var w:Vector3=PhysicsServer3D.body_get_state(body.get_rid(),PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY)
	var t:Transform3D=PhysicsServer3D.body_get_state(body.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM)
	var solver:Dictionary=body.actual
	return {"frame":Engine.get_physics_frames(),"id":body.get_instance_id(),"rid":body.get_rid().get_id(),"mass":body.mass,"inertia":v(body.inertia),"com_mode":body.center_of_mass_mode,"com_setting":v(body.center_of_mass),"pos":v(body.global_position),"basis":basis_array(body.global_basis),"v":v(body.linear_velocity),"w":v(body.angular_velocity),"server_pos":v(t.origin),"server_basis":basis_array(t.basis),"server_v":v(p),"server_w":v(w),"active_shapes":active_count,"owner_shapes":total_count,"server_shapes":PhysicsServer3D.body_get_shape_count(body.get_rid()),"owners":owners,"dents":body.dents.duplicate(true),"retired":body.retired,"freeze":body.freeze,"parked":body.parked,"actual_solver":{} if solver.is_empty() else {"frame":solver.frame,"enabled_shapes":solver.enabled_shapes,"com":v(solver.com),"inv_inertia":v(solver.inv_inertia),"inv_mass":solver.inv_mass,"position":v(solver.position),"basis":basis_array(solver.basis),"v":v(solver.v),"w":v(solver.w),"gravity":v(solver.gravity),"contacts":solver.contacts}}
func make_actor(world:Node3D,id:String,p:Vector3,dir:Vector3,speed:float,background_v:Vector3)->RigidBody3D:
	var spec:=CareerTireArt.lookup("heavy_truck")
	var actor:=RigidBody3D.new();actor.name=id;actor.mass=spec.mass;actor.inertia=CareerRuntime.ring_inertia(spec);actor.gravity_scale=0.;actor.linear_damp_mode=RigidBody3D.DAMP_MODE_REPLACE;actor.angular_damp_mode=RigidBody3D.DAMP_MODE_REPLACE;actor.linear_damp=0.;actor.angular_damp=0.;actor.continuous_cd=true;actor.contact_monitor=true;actor.max_contacts_reported=64;actor.collision_layer=4;actor.collision_mask=2
	var c:=CollisionShape3D.new();var cylinder:=CylinderShape3D.new();cylinder.radius=spec.radius;cylinder.height=spec.width;c.shape=cylinder;c.rotation.x=PI*.5;actor.add_child(c)
	var axis:=dir.cross(Vector3.UP).normalized()
	if axis.length_squared()<.2:axis=dir.cross(Vector3.FORWARD).normalized()
	var up:=axis.cross(dir).normalized()
	actor.transform=Transform3D(Basis(dir,up,axis),p)
	actor.freeze=true;world.add_child(actor)
	# Explicit staged test actor only; release once after actual seating tick.
	actor.set_meta("contract_initial_v",dir*speed+background_v)
	actor.set_meta("contract_initial_w",-axis*speed/float(spec.radius))
	return actor
func release_actor(actor:RigidBody3D)->void:
	actor.freeze=false;actor.linear_velocity=actor.get_meta("contract_initial_v");actor.angular_velocity=actor.get_meta("contract_initial_w")
func actor_state(actor:RigidBody3D)->Dictionary:
	return {"id":actor.get_instance_id(),"pos":v(actor.global_position),"basis":basis_array(actor.global_basis),"v":v(actor.linear_velocity),"w":v(actor.angular_velocity),"mass":actor.mass,"contacts":actor.get_contact_count()}
func row(body:ProbeBarrel,actor:RigidBody3D,phase:String,step:int)->void:
	rows.append({"phase":phase,"step":step,"body":snap(body),"actor":actor_state(actor)})
func actual_actor_clear(body:ProbeBarrel,actor:RigidBody3D)->bool:
	var c:=actor.get_child(0) as CollisionShape3D
	if not is_instance_valid(c):return false
	var q:=PhysicsShapeQueryParameters3D.new();q.shape=c.shape;q.transform=actor.global_transform*c.transform;q.collision_mask=2
	for hit in body.get_world_3d().direct_space_state.intersect_shape(q,4):
		if hit.get("collider")==body:return false
	return true
func ray_support(body:ProbeBarrel,theta:float,y:float)->Dictionary:
	var d:=Vector3(cos(theta),0,sin(theta))
	var local_from:=d*.9+Vector3.UP*y
	var local_to:=Vector3.UP*y
	var q:=PhysicsRayQueryParameters3D.create(body.global_transform*local_from,body.global_transform*local_to,2)
	var hit:=body.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.get("collider")!=body or hit.get("rid")!=body.get_rid():return {}
	var p:Vector3=body.global_transform.affine_inverse()*Vector3(hit.position)
	return {"theta":theta,"y":y,"radius":p.dot(d),"local":v(p),"shape":int(hit.shape),"owner":body.shape_find_owner(int(hit.shape)),"rid":body.get_rid().get_id(),"normal":v(body.global_basis.inverse()*Vector3(hit.normal))}
func probes(body:ProbeBarrel,theta:float,y:float)->Array:
	var out:Array=[]
	for da in [-.003,0.,.003]:
		for dy in [-.003,0.,.003]:
			var q:=ray_support(body,theta+float(da),y+float(dy))
			out.append(q)
	out.append(ray_support(body,theta+PI,y))
	return out
func hulls(body:ProbeBarrel,theta:float,y:float,margin:float)->Dictionary:
	var cuts:Array[float]=[-.5,lerpf(-.5,y,.5),y,lerpf(y,.5,.5),.5]
	if y<-.40001 or y>.40001:return {}
	var result:Array[ConvexPolygonShape3D]=[]
	var witnesses:Array=[]
	for j in SLABS:
		for i in SECTORS:
			var points:=PackedVector3Array()
			var a0:=theta+TAU*float(i)/SECTORS
			var a1:=theta+TAU*float(i+1)/SECTORS
			for yi in 3:
				var h:=lerpf(cuts[j],cuts[j+1],float(yi)*.5)
				points.append(Vector3(0,h,0))
				for ai in 3:
					var a:=lerpf(a0,a1,float(ai)*.5)
					# Existing radial collision-versus-visual offset retained,
					# never add volume outside original source cylinder.
					var r:=clampf(body.shell_radius(a,h)+EXISTING_VISUAL_OFFSET,0.01,R)
					points.append(Vector3(cos(a)*r,h,sin(a)*r))
			var actual_points:Array=[]
			for p in points:
				if not p.is_finite() or Vector2(p.x,p.z).length()>R+.000001 or absf(p.y)>.500001:return {}
				actual_points.append(v(p))
			var h:=ConvexPolygonShape3D.new();h.margin=margin;h.points=points
			result.append(h);witnesses.append({"sector":i,"slab":j,"points":actual_points})
	return {"shapes":result,"points":witnesses,"cuts":cuts,"theta":theta,"y":y}
func energy(body:ProbeBarrel)->float:
	var w:=body.global_basis.inverse()*body.angular_velocity
	return .5*body.mass*body.linear_velocity.length_squared()+.5*w.dot(body.inertia*w)
func same_state(a:Dictionary,b:Dictionary)->bool:
	for k in ["id","rid","mass","inertia","pos","basis","v","w","server_pos","server_basis","server_v","server_w"]:
		if a[k]!=b[k]:return false
	return true
func _run()->void:
	if OS.get_environment("BARREL_FINITE_DENT_ISOLATED")!="1" or not OS.get_environment("XDG_DATA_HOME").contains("barrel-finite-dent-qa"):
		printerr("isolated disposable user data required");quit(2);return
	var args:=OS.get_cmdline_user_args()
	var review:bool="--barrel-finite-dent-review" in args and "--no-barrel-finite-dent-review" not in args
	var case_name:="center"
	for a in args:
		if a.begins_with("--barrel-dent-case="):case_name=a.trim_prefix("--barrel-dent-case=")
	if case_name not in ["center","glance"]:quit(2);return
	ck("actual Jolt 120Hz, unchanged source project",str(ProjectSettings.get_setting("physics/3d/physics_engine"))=="Jolt Physics" and Engine.physics_ticks_per_second==120)
	var world:=Node3D.new();root.add_child(world)
	var debris:=Node3D.new();world.add_child(debris)
	var body:=ProbeBarrel.new();var mat:=StandardMaterial3D.new();body.setup(true,mat)
	body.gravity_scale=0.;body.linear_damp_mode=RigidBody3D.DAMP_MODE_REPLACE;body.angular_damp_mode=RigidBody3D.DAMP_MODE_REPLACE;body.linear_damp=0.;body.angular_damp=0.
	world.add_child(body)
	var original_mesh:PackedVector3Array=body.shell.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var owners:=body.get_shape_owners()
	if owners.size()!=1:ck("one actual original collision owner",false);quit(3);return
	var old_owner:int=owners[0]
	var original_shape:=body.shape_owner_get_shape(old_owner,0) as CylinderShape3D
	ck("actual original finite barrel and unchanged collision cylinder",is_instance_valid(original_shape) and absf(body.mass-MASS)<.00001 and absf(original_shape.radius-R)<.00001 and absf(original_shape.height-HEIGHT)<.00001 and PhysicsServer3D.body_get_shape_count(body.get_rid())==1)
	if original_shape==null:quit(3);return
	var first_actor:=make_actor(world,"FirstActualTire",Vector3(-1.727,.05,0. if case_name=="center" else .18),Vector3.RIGHT,10.,Vector3.ZERO)
	body.bind_sources(first_actor,debris);body.park(false)
	var accepted:Array[Dictionary]=[]
	body.solver_contact.connect(func(d:Dictionary)->void:
		var a:RigidBody3D=d.actor
		accepted.append({"actor_id":a.get_instance_id(),"direct":d.direct,"frame":Engine.get_physics_frames(),"impulse":d.impulse_ns,"energy":d.relative_energy_j,"relative_speed":d.relative_speed,"local_contact":v(d.local_contact),"body_before":v(d.body_before),"body_after":v(d.body_after),"body_spin":v(d.body_spin),"dent_depth":d.get("dent_depth_m",0.),"evidence_type":d.evidence_type}))
	await physics_frame
	release_actor(first_actor)
	var first_id:=first_actor.get_instance_id()
	var last_actual_contact_frame:=-1
	var no_contact_ticks:=0
	var last_clear_solver_frame:=-1
	var separated:=false
	for i in 360:
		await physics_frame
		row(body,first_actor,"first",i+1)
		var solver_frame:int=body.actual.get("frame",-1)
		var touched:=false
		for c in body.contacts:
			if int(c.actor_id)==first_id and int(c.frame)==solver_frame:touched=true
		if touched:last_actual_contact_frame=solver_frame;no_contact_ticks=0;last_clear_solver_frame=-1
		elif last_actual_contact_frame>=0 and solver_frame>last_actual_contact_frame and not body.get_colliding_bodies().has(first_actor) and not first_actor.get_colliding_bodies().has(body) and actual_actor_clear(body,first_actor):
			if solver_frame>last_clear_solver_frame:no_contact_ticks+=1;last_clear_solver_frame=solver_frame
		else:no_contact_ticks=0;last_clear_solver_frame=-1
		if no_contact_ticks>=2 and not accepted.is_empty() and not body.dents.is_empty() and first_actor.global_position.distance_to(body.global_position)>R+float(CareerTireArt.lookup("heavy_truck").radius)+.10:
			separated=true;break
	ck("genuine first direct solver impact and actual visual dent",not accepted.is_empty() and accepted[0].actor_id==first_id and accepted[0].direct and accepted[0].impulse>0.08 and accepted[0].evidence_type=="solver_manifold" and not body.dents.is_empty() and accepted[0].dent_depth>=.02 and original_mesh!=body.shell.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] and body.visible and not body.retired and debris.get_child_count()==0)
	ck("actual first actor separates, two direct no-contact ticks and clearance",separated and no_contact_ticks>=2 and last_actual_contact_frame>=0)
	var report:Dictionary={"actual_first_separated":separated,"last_actual_contact_frame":last_actual_contact_frame,"no_contact_ticks":no_contact_ticks,"last_clear_solver_frame":last_clear_solver_frame}
	if separated and not body.dents.is_empty():
		var dent:Dictionary=body.dents[0].duplicate(true)
		var theta:=float(dent.angle);var y:=float(dent.y)
		var old_probes:=probes(body,theta,y)
		ck("actual original cylinder yields all ten local support rays",old_probes.size()==10 and old_probes.all(func(q):return not q.is_empty() and absf(float(q.radius)-R)<.005 and int(q.owner)==old_owner))
		var candidate:=hulls(body,theta,y,original_shape.margin)
		ck("exact bounded source dent wedge geometry entirely inside old cylinder",not candidate.is_empty() and candidate.shapes.size()==48)
		if not candidate.is_empty():
			var before:=snap(body);var energy_before:=energy(body);var old_com:Vector3=body.actual.com
			var new_owner:=-1
			if review:
				# Actual direct-state original auto COM known from solver. Preserve it,
				# original mass/inertia, no new physical pose or velocity assignment.
				body.center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM;body.center_of_mass=old_com
				new_owner=body.create_shape_owner(body);body.shape_owner_set_disabled(new_owner,true)
				for shape in candidate.shapes:body.shape_owner_add_shape(new_owner,shape)
				# Same non-yielding main-thread batch, no actual solver step between.
				body.shape_owner_set_disabled(old_owner,true);body.shape_owner_set_disabled(new_owner,false)
			var after:=snap(body)
			ck("actual same RID mass inertia pose velocity at atomic owner swap",same_state(before,after) and absf(energy(body)-energy_before)<.000001 and before.frame==after.frame and old_com.length()<.00001)
			ck("actual original cylinder or 48 new active shapes, no mixed owner state",after.active_shapes==(48 if review else 1) and after.server_shapes==(49 if review else 1) and body.is_shape_owner_disabled(old_owner)==review and (not review or (not body.is_shape_owner_disabled(new_owner) and body.shape_owner_get_shape_count(new_owner)==48)))
			var next_state:Dictionary={}
			for k in 2:
				await physics_frame
				next_state=snap(body);row(body,first_actor,"post_swap",k+1)
				if int(body.actual.get("frame",-1))>int(before.actual_solver.frame):break
			var direct_com:Vector3=body.actual.com;var inverse:Vector3=body.actual.inv_inertia
			var original_inverse:=Vector3(before.actual_solver.inv_inertia[0],before.actual_solver.inv_inertia[1],before.actual_solver.inv_inertia[2])
			ck("actual next solver preserves COM/inertia and free-space physical energy",direct_com.distance_to(old_com)<.00001 and inverse.distance_to(original_inverse)<.00001 and absf(energy(body)-energy_before)<=maxf(.001,energy_before*.0005) and next_state.active_shapes==(48 if review else 1) and next_state.rid==before.rid and int(next_state.actual_solver.frame)>int(before.actual_solver.frame) and int(next_state.actual_solver.enabled_shapes)==(48 if review else 1))
			var new_probes:=probes(body,theta,y)
			var same_rid:=new_probes.size()==10 and new_probes.all(func(q):return not q.is_empty() and int(q.rid)==body.get_rid().get_id() and int(q.owner)==(new_owner if review else old_owner))
			var center_reduction:=0.;var min_near_reduction:=INF;var opposite_shift:=INF
			if same_rid and old_probes.all(func(q):return not q.is_empty()):
				center_reduction=float(old_probes[4].radius)-float(new_probes[4].radius)
				for k in 9:min_near_reduction=minf(min_near_reduction,float(old_probes[k].radius)-float(new_probes[k].radius))
				opposite_shift=absf(float(old_probes[9].radius)-float(new_probes[9].radius))
			ck("actual direct-space dent radius and seam-neighborhood support on same RID",same_rid and (center_reduction>=.02 and min_near_reduction>=.015 if review else absf(center_reduction)<.005 and absf(min_near_reduction)<.005) and opposite_shift<=.015)
			report.merge({"dent":dent,"source_hull_points":candidate.points,"cuts":candidate.cuts,"old_owner":old_owner,"new_owner":new_owner,"before":before,"after":after,"next_solver":next_state,"before_energy":energy_before,"next_energy":energy(body),"old_probes":old_probes,"new_probes":new_probes,"center_reduction":center_reduction,"min_near_reduction":min_near_reduction,"opposite_shift":opposite_shift})
			# Actual new staged actor relative to the real moved/rotated first body.
			# No source body pose/velocity writes, old actor remains in scene.
			var radial:=Vector3(cos(theta),0,sin(theta))
			var dir:=-(body.global_basis*radial).normalized()
			var local_spawn:=Vector3(cos(theta)*(R+float(CareerTireArt.lookup("heavy_truck").radius)+.22),y,sin(theta)*(R+float(CareerTireArt.lookup("heavy_truck").radius)+.22))
			var world_spawn:=body.global_transform*local_spawn
			var second_actor:=make_actor(world,"SecondActualTire",world_spawn,dir,10.,body.linear_velocity)
			body.bind_sources(second_actor,debris)
			await physics_frame
			var second_id:=second_actor.get_instance_id()
			var second_clear:=actual_actor_clear(body,second_actor) and not second_actor.get_colliding_bodies().has(body)
			ck("actual second staged actor is physically clear before release",second_clear)
			if second_clear:release_actor(second_actor)
			var second_start:=body.global_position
			var direct_second:=false
			var second_accepted:Dictionary={}
			var true_solver_owner:=false
			for k in (160 if second_clear else 0):
				await physics_frame
				row(body,second_actor,"second",k+1)
				for a in accepted:
					if int(a.actor_id)==second_id and a.direct:
						direct_second=true;second_accepted=a;break
				for c in body.contacts:
					if int(c.actor_id)==second_id and int(c.shape_owner)==(new_owner if review else old_owner) and Vector3(c.impulse[0],c.impulse[1],c.impulse[2]).length()>.045 and float(c.signed_gap)<=.0005:true_solver_owner=true
			var forward_delta:=0.;var local_angular_delta:=INF;var local_y_delta:=INF
			if direct_second:
				var p:Vector3=Vector3(second_accepted.local_contact[0],second_accepted.local_contact[1],second_accepted.local_contact[2])
				local_angular_delta=absf(wrapf(atan2(p.z,p.x)-theta,-PI,PI));local_y_delta=absf(p.y-y)
				var bv:=Vector3(second_accepted.body_before[0],second_accepted.body_before[1],second_accepted.body_before[2])
				var av:=Vector3(second_accepted.body_after[0],second_accepted.body_after[1],second_accepted.body_after[2])
				forward_delta=(av-bv).dot(dir)
			ck("actual next finite tire direct solver contact on same actual collision owner",direct_second and true_solver_owner and local_angular_delta<=.35 and local_y_delta<=.25 and forward_delta>0.05 and body.global_position.distance_to(second_start)>.05 and not body.retired and debris.get_child_count()==0 and body.get_rid().get_id()==before.rid)
			report.merge({"second_actor_id":second_id,"second_clear":second_clear,"second_direct":direct_second,"second_solver_owner":true_solver_owner,"second_accepted":second_accepted,"second_forward_delta_mps":forward_delta,"second_angle_delta_rad":local_angular_delta if is_finite(local_angular_delta) else null,"second_y_delta_m":local_y_delta if is_finite(local_y_delta) else null})
		else:ck("actual first geometry/second contact incomplete",false)
	else:ck("actual first geometry/second contact incomplete",false)
	var result:Dictionary={"isolated_not_gameplay":true,"finite_collision_not_softbody":true,"no_general_multi_dent_claim":true,"review":review,"case":case_name,"actual_physics_hz":Engine.physics_ticks_per_second,"actual_physics_engine":str(ProjectSettings.get_setting("physics/3d/physics_engine")),"first_actor_id":first_id,"source_accepted":accepted,"actual_direct_solver_contacts":body.contacts,"rows":rows,"report":report,"checks":checks,"failures":failures}
	var f:=FileAccess.open("user://barrel-finite-dent-witness.json",FileAccess.WRITE)
	if f==null:quit(4);return
	f.store_string(JSON.stringify(result));f.close()
	print("BARREL_FINITE_DENT_CONTRACT %d/%d"%[checks-failures,checks]);quit(0 if failures==0 else 1)
