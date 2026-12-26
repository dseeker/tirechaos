class_name StormSupportedRest
extends RefCounted
## Physical observation only. A supported contact can chatter above the old
## angular threshold forever. Require a bounded position AND orientation
## envelope across a complete witness; never sleep, freeze or move the body.
const HOLD_SECONDS:=5.0
const SUPPORT_INTERVAL:=0.05
const MAX_LINEAR:=0.18
const MAX_ANGULAR:=1.5
const MAX_RIM:=0.72
const MAX_DRIFT:=0.04
const MAX_ROTATION:=0.25
const SUPPORT_GAP:=0.04
var duration:=0.0
var anchor:=Vector3.ZERO
var anchor_q:=Quaternion.IDENTITY
var last_position:=Vector3.ZERO
var last_q:=Quaternion.IDENTITY
var path_length:=0.0
var rotation_path:=0.0
var support_age:=SUPPORT_INTERVAL
var supported:=false
var max_drift:=0.0
var max_rotation:=0.0

func reset()->void:
	duration=0.
	path_length=0.
	rotation_path=0.
	max_drift=0.
	max_rotation=0.

static func enabled_for_args(args:PackedStringArray)->bool:
	# Production uses the witnessed physical-rest rule. Keep the older
	# explicit supported flag compatible; an explicit legacy request wins
	# when comparing matched runs or diagnosing regressions.
	return not args.has("--storm-legacy-rest")

static func slow_enough(velocity:Vector3,angular:Vector3,radius:float)->bool:
	return velocity.is_finite() and angular.is_finite() and velocity.length_squared()<=MAX_LINEAR*MAX_LINEAR and angular.length()<=MAX_ANGULAR and angular.length()*maxf(.01,radius)<=MAX_RIM

func step(position:Vector3,q:Quaternion,velocity:Vector3,angular:Vector3,radius:float,has_support:bool,delta:float)->bool:
	if not position.is_finite() or not q.is_finite() or not slow_enough(velocity,angular,radius) or not has_support or delta<=0.:
		reset()
		return false
	if duration==0.:
		anchor=position
		anchor_q=q
		last_position=position
		last_q=q
	path_length+=position.distance_to(last_position)
	rotation_path+=q.angle_to(last_q)
	last_position=position
	last_q=q
	var drift:=position.distance_to(anchor)
	var rot:=q.angle_to(anchor_q)
	max_drift=maxf(max_drift,drift)
	max_rotation=maxf(max_rotation,rot)
	# A very slow coherent creep/spin must not qualify merely because
	# each step, or even the complete envelope, is small. Oscillatory
	# solver contact jitter has substantial path length but little net motion.
	if drift>MAX_DRIFT or rot>MAX_ROTATION:
		reset()
		return false
	duration+=delta
	if duration+0.000001<HOLD_SECONDS:return false
	if (drift>.012 and drift>=path_length*.8) or (rot>.05 and rot>=rotation_path*.8):
		reset()
		return false
	return true

static func shape_radius(shape:Shape3D)->float:
	if shape is CylinderShape3D:return sqrt(shape.radius*shape.radius+shape.height*shape.height*.25)
	if shape is BoxShape3D:return shape.size.length()*.5
	return 0.

static func rim_radius(shape:Shape3D)->float:
	# Actual tire radial dimension; box witnesses use farthest vertex.
	if shape is CylinderShape3D:return shape.radius
	return shape_radius(shape)

static func has_collision_support(body:RigidBody3D,collider:CollisionShape3D,mask:int)->bool:
	if collider.disabled or collider.shape==null:return false
	var radius:=shape_radius(collider.shape)
	if radius<=0.:return false
	var center:=collider.global_position
	var ray:=PhysicsRayQueryParameters3D.create(center,center-Vector3.UP*(radius*2.5+.1),mask,[body.get_rid()])
	var hit:=body.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():return false
	var normal:Vector3=hit.normal
	if normal.y<.25:return false
	var basis:=collider.global_basis.orthonormalized()
	var extent:=0.
	if collider.shape is CylinderShape3D:
		var s:CylinderShape3D=collider.shape
		var axial:=absf(normal.dot(basis.y))
		extent=s.radius*sqrt(maxf(0.,1.-axial*axial))+s.height*.5*axial
	elif collider.shape is BoxShape3D:
		var h:Vector3=collider.shape.size*.5
		extent=absf(normal.dot(basis.x))*h.x+absf(normal.dot(basis.y))*h.y+absf(normal.dot(basis.z))*h.z
	var gap:=normal.dot(center-Vector3(hit.position))-extent
	return gap>=-.10 and gap<=SUPPORT_GAP

func observe(body:RigidBody3D,collider:CollisionShape3D,mask:int,delta:float)->bool:
	var radius:=rim_radius(collider.shape)
	if radius<=0. or not slow_enough(body.linear_velocity,body.angular_velocity,radius):
		reset()
		support_age=SUPPORT_INTERVAL
		return false
	support_age+=delta
	if support_age+0.000001>=SUPPORT_INTERVAL:
		support_age=0.
		supported=has_collision_support(body,collider,mask)
	return step(body.global_position,body.global_basis.get_rotation_quaternion(),body.linear_velocity,body.angular_velocity,radius,supported,delta)
