class_name SceneryPhysics
extends Node3D
## Render instance positions and physical geometry derive from the same
## scanned mesh. Main wood (not leaves) is solid; low grass is deformable art.
var world:Node3D
var fixed:Array[StaticBody3D]=[]
var loose:Array[RigidBody3D]=[]
var source_hulls:Dictionary={}
var wood_faces:Dictionary={}
var saved_motion:Dictionary={}
var contact_clock:Dictionary={}
const LOOSE_MAX:=24

func setup(terrain:Node3D)->void:
	world=terrain

func hull(mesh:Mesh,basis:Basis,center:Vector3=Vector3.ZERO)->ConvexPolygonShape3D:
	var id:=mesh.get_instance_id()
	if not source_hulls.has(id):
		var raw:=mesh.create_convex_shape(true,true)
		source_hulls[id]=raw.points
	var points:=PackedVector3Array()
	for p in source_hulls[id]:points.append(basis*(p-center))
	var shape:=ConvexPolygonShape3D.new()
	shape.points=points
	return shape

func _material(friction:float,bounce:float)->PhysicsMaterial:
	var p:=PhysicsMaterial.new()
	p.friction=friction
	p.bounce=bounce
	return p

func _add_shape(body:PhysicsBody3D,shape:Shape3D)->void:
	var ch:=CollisionShape3D.new()
	ch.shape=shape
	body.add_child(ch)

func _static(shape:Shape3D, tr:Transform3D, kind:String)->StaticBody3D:
	var body:=StaticBody3D.new()
	body.name="Scenery_%s_%03d"%[kind,fixed.size()]
	body.add_to_group("scenery_obstacle")
	body.set_meta("scenery_kind",kind)
	body.collision_layer=1
	body.collision_mask=4|8
	body.physics_material_override=_material(0.82 if kind=="timber" or kind=="tree" else 0.75,0.12)
	_add_shape(body,shape)
	add_child(body)
	body.transform=tr
	fixed.append(body)
	return body

## True hull around each existing rock visible transform. Larger stones stay
## anchored, smaller loose stones carry mass and move on Jolt contact.
## Return visual transforms only for anchored stones; moving bodies own mesh.
func rocks(mesh:Mesh,transforms:Array[Transform3D])->Array[Transform3D]:
	var anchored:Array[Transform3D]=[]
	var aabb:=mesh.get_aabb()
	var center:=aabb.get_center()
	for tr in transforms:
		# No physically unreachable backdrop body.
		if world.outside_map(tr.origin):
			anchored.append(tr)
			continue
		var sz:=tr.basis.get_scale()
		var rotation:=tr.basis.orthonormalized()
		var collider_basis:=rotation.inverse()*tr.basis
		var extents:=aabb.size*sz
		var shape:=hull(mesh,collider_basis,center)
		var exact:=Transform3D(rotation,tr*center)
		if maxf(extents.x,maxf(extents.y,extents.z))<1.10 and loose.size()<LOOSE_MAX:
			var r:=RigidBody3D.new()
			r.name="Scenery_LooseStone_%03d"%loose.size()
			r.add_to_group("scenery_obstacle")
			r.set_meta("scenery_kind","loose_stone")
			r.collision_layer=8
			r.collision_mask=1|4|8
			# Approximate stone volume and density; no invented impulse.
			r.mass=clampf(extents.x*extents.y*extents.z*0.43*2400.0,2.0,650.0)
			r.physics_material_override=_material(0.92,0.12)
			r.continuous_cd=true
			r.linear_damp=0.28
			r.angular_damp=0.45
			_add_shape(r,shape)
			var visual:=MeshInstance3D.new()
			visual.mesh=WebProfile.visual_mesh(mesh,650)
			if WebProfile.compatibility():visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			visual.transform=Transform3D(collider_basis,-(collider_basis*center))
			r.add_child(visual)
			add_child(r)
			r.transform=exact
			# Existing placement embeds rocks in soil; a loose one is seated
			# atop actual ground with lowest hull point just touching.
			var lift:=0.0
			for p in shape.points:
				var q:Vector3=exact*p
				lift=maxf(lift,world.height(q.x,q.z)-q.y)
			r.position.y+=lift+0.013
			r.sleeping=true
			loose.append(r)
		else:
			_static(shape,exact,"rock")
			anchored.append(tr)
	return anchored

func trees(mesh:Mesh,transforms:Array[Transform3D],asset:String)->void:
	# Actual wood surface triangles, not a canopy-sized proxy or a cylinder
	# centered at an unrelated model origin. The original fir is offset 5m.
	var id:=mesh.get_instance_id()
	if not wood_faces.has(id):
		var f:=PackedVector3Array()
		for si in mesh.get_surface_count():
			var mat:=mesh.surface_get_material(si)
			var name:=mat.resource_name if mat!=null else ""
			var solid:=("island_tree_02" in name and not "leaves" in name and not "branches" in name) if asset=="windswept_tree" else ("branches" in name and not "dead" in name)
			if not solid:continue
			var data:=mesh.surface_get_arrays(si)
			var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
			var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
			if indices.is_empty():f.append_array(vertices)
			else:
				for i in indices:f.append(vertices[i])
		wood_faces[id]=f
	var faces:PackedVector3Array=wood_faces[id]
	if faces.size()<3:return
	for tr in transforms:
		if world.outside_map(tr.origin):continue
		var r:=tr.basis.orthonormalized()
		var s:=r.inverse()*tr.basis
		var f:=PackedVector3Array()
		f.resize(faces.size())
		for i in faces.size():f[i]=s*faces[i]
		var shape:=ConcavePolygonShape3D.new()
		shape.backface_collision=true
		shape.set_faces(f)
		_static(shape,Transform3D(r,tr.origin),"tree")

func box(size:Vector3,pos:Vector3,kind:String="timber",basis:=Basis.IDENTITY)->StaticBody3D:
	if world.outside_map(pos):return null
	var shape:=BoxShape3D.new()
	shape.size=size
	return _static(shape,Transform3D(basis,pos),kind)

func begin_attempt()->void:
	contact_clock.clear()

func snapshot()->Dictionary:
	var out:Dictionary={}
	for body in loose:
		if is_instance_valid(body):out[str(body.name)]=body.transform
	return out

func restore(frame:Dictionary)->void:
	for body in loose:
		if is_instance_valid(body) and frame.has(str(body.name)):body.transform=frame[str(body.name)]

func freeze_motion(enabled:bool)->void:
	for body in loose:
		if not is_instance_valid(body):continue
		if enabled:
			if not body.freeze:saved_motion[body.name]=[body.linear_velocity,body.angular_velocity,body.sleeping]
			body.freeze=true
		else:
			body.freeze=false
			if saved_motion.has(body.name):
				body.linear_velocity=saved_motion[body.name][0]
				body.angular_velocity=saved_motion[body.name][1]
				body.sleeping=saved_motion[body.name][2]
	if not enabled:saved_motion.clear()

## Actual measured Jolt impulses, sampled from current tire manifold.
func contacts(tire:RigidBody3D,clock:float)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	var state:=PhysicsServer3D.body_get_direct_state(tire.get_rid())
	if state==null:return result
	var by_body:Dictionary={}
	for i in state.get_contact_count():
		var body:=state.get_contact_collider_object(i)
		if not is_instance_valid(body) or not body.is_in_group("scenery_obstacle"):continue
		var j:=state.get_contact_impulse(i).length()
		if not is_finite(j) or j<=0.0:continue
		var id:=body.get_instance_id()
		if not by_body.has(id):by_body[id]={"body":body,"impulse":0.0,"point":Vector3.ZERO}
		by_body[id].impulse+=j
		by_body[id].point+=state.get_contact_local_position(i)*j
	for id in by_body:
		var hit:Dictionary=by_body[id]
		# Ignore support loads; report real impact impulses rather than
		# terrain overlap or cosmetic geometry tests.
		if hit.impulse<maxf(0.25,tire.mass*0.35) or clock-float(contact_clock.get(id,-99.0))<0.35:continue
		contact_clock[id]=clock
		hit.point/=hit.impulse
		result.append(hit)
	return result
