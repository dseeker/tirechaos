extends RefCounted
## Real raised lane source and external occlusion only. This is measured
## physical cylinder sample LOS + the actual render-only box lip; not a
## claim of complete GPU visibility of every tire texel.
const ENDPOINT_EPS_M:=.002
const RING_SAMPLES:=24

static func source_box(shape:CollisionShape3D)->BoxShape3D:
	if not is_instance_valid(shape) or shape.disabled or not shape.shape is BoxShape3D:return null
	# Existing actual Trial lane is horizontal and unscaled; unsupported
	# geometry must not be extrapolated as an artificial camera platform.
	if shape.global_basis.y.distance_to(Vector3.UP)>.001 or absf(shape.global_basis.x.length()-1.)>.001 or absf(shape.global_basis.z.length()-1.)>.001:return null
	return shape.shape as BoxShape3D

static func inside_lane(shape:CollisionShape3D,p:Vector3,margin:float=0.)->bool:
	var box:=source_box(shape)
	if box==null:return false
	var q:=shape.to_local(p)
	var half:=box.size*.5
	return absf(q.x)<=half.x-margin and absf(q.z)<=half.z-margin

static func source_mount(shape:CollisionShape3D,p:Vector3,desired:Vector3,distance:float,eye_height:float,margin:float)->Dictionary:
	var box:=source_box(shape)
	if box==null or not inside_lane(shape,p):return {"supported":false,"position":desired}
	var offset:=Vector3(desired.x-p.x,0.,desired.z-p.z)
	if offset.length()<.001 or distance<=.001:return {"supported":false,"position":desired}
	var base:=offset.normalized()*distance
	# Preserve the actual authored horizontal standoff. Search the
	# nearest supported azimuth, rather than inventing a raised floor
	# outside the lane or seating on the strip itself.
	for i in range(37):
		for sign_value:float in ([-1.,1.] if i>0 else [0.]):
			var turn:=float(i)*5.*sign_value
			var q:=p+base.rotated(Vector3.UP,deg_to_rad(turn))
			if not inside_lane(shape,q,margin):continue
			var local:=shape.to_local(q)
			var supported:=shape.to_global(Vector3(local.x,box.size.y*.5+eye_height,local.z))
			return {"supported":true,"position":supported,"actual_turn_deg":turn,"actual_standoff_m":Vector2(supported.x-p.x,supported.z-p.z).length(),"eye_height":eye_height}
	return {"supported":false,"position":desired}

static func cylinder_shape(subject:RigidBody3D)->CollisionShape3D:
	if not is_instance_valid(subject):return null
	for node in subject.get_children():
		if node is CollisionShape3D and not node.disabled and node.shape is CylinderShape3D:return node
	return null

static func cylinder_points(subject:RigidBody3D)->Array[Vector3]:
	var result:Array[Vector3]=[]
	var source:=cylinder_shape(subject)
	if source==null:return result
	var cylinder:=source.shape as CylinderShape3D
	for side:float in [-1.,1.]:
		for i in RING_SAMPLES:
			var a:=TAU*float(i)/RING_SAMPLES
			result.append(source.to_global(Vector3(cos(a)*cylinder.radius,side*cylinder.height*.5,sin(a)*cylinder.radius)))
	result.append(source.global_position)
	return result

static func lip_occlusion(eye:Vector3,p:Vector3,lips:Array[MeshInstance3D])->bool:
	for lip in lips:
		if not is_instance_valid(lip) or not lip.is_visible_in_tree() or not lip.mesh is BoxMesh:continue
		var hit:Variant=lip.get_aabb().intersects_segment(lip.to_local(eye),lip.to_local(p))
		if hit is Vector3 and lip.to_global(hit).distance_to(p)>ENDPOINT_EPS_M:return true
	return false

static func measure(cam:Camera3D,eye:Vector3,subject:RigidBody3D,lips:Array[MeshInstance3D])->Dictionary:
	if not is_instance_valid(cam) or not is_instance_valid(subject) or not subject.is_visible_in_tree() or not eye.is_finite():return {"valid":false,"clear":false,"samples":0,"physical_blocked":0,"lip_blocked":0}
	var points:=cylinder_points(subject)
	if points.is_empty():return {"valid":false,"clear":false,"samples":0,"physical_blocked":0,"lip_blocked":0}
	var space:=cam.get_world_3d().direct_space_state
	var physical_blocked:=0
	var lip_blocked:=0
	for p in points:
		var ray:=PhysicsRayQueryParameters3D.create(eye,p,7,[subject.get_rid()])
		ray.hit_back_faces=true
		var hit:=space.intersect_ray(ray)
		# A tire touching the lane at the requested endpoint does not
		# occlude that endpoint; actual intervening geometry always does.
		if not hit.is_empty() and Vector3(hit.position).distance_to(p)>ENDPOINT_EPS_M:physical_blocked+=1
		if lip_occlusion(eye,p,lips):lip_blocked+=1
	return {"valid":true,"clear":physical_blocked==0 and lip_blocked==0,"samples":points.size(),"physical_blocked":physical_blocked,"lip_blocked":lip_blocked}
