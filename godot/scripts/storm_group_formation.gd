class_name StormGroupFormation
extends RefCounted
## Camera-only opt-in live storm group. Selection is actual nearby moving
## bodies, never score, hit, target, replay metadata or physical mutation.
const CELL:=16.
const MIN_SPEED:=8.
const MIN_MEMBERS:=3
const MAX_SEEDS:=160
const MAX_MEMBERS:=24
const HOLD_REACQUIRE:=1.4
const GROUP_LABEL:="GROUP FORMATION"
var members:Array[RigidBody3D]=[]
var latched_ids:Array[String]=[]
var active:=false
var elapsed:=0.
var inactive_seconds:=0.
var retry_remaining:=0.
var selection_serial:=0
var selection_reason:="not_selected"
var centroid:=Vector3.ZERO
var filtered_center:=Vector3.ZERO
var last_center:=Vector3.ZERO
var velocity:=Vector3.ZERO
var envelope:=0.
var camera_distance:=0.
var desired_fov:=65.
var yaw:=0.
var phase:=0.
var safety:=FormationDrone.new()
func reset()->void:
	members.clear();latched_ids.clear();active=false;elapsed=0.;inactive_seconds=0.;retry_remaining=0.;selection_reason="manual_reset"
func _key(p:Vector3)->Vector3i:
	return Vector3i(floori(p.x/CELL),floori(p.y/CELL),floori(p.z/CELL))
func _eligible(body:RigidBody3D)->bool:
	return is_instance_valid(body) and body.visible and body.global_position.is_finite() and body.linear_velocity.is_finite() and body.linear_velocity.length()>=MIN_SPEED
func choose(bodies:Array[RigidBody3D],front:float,local_focus:=Vector3(INF,INF,INF))->Array[RigidBody3D]:
	# Grid built only at explicit manual selection or exhausted membership;
	# never O(n^2) global scans in the ordinary render loop.
	var grid:Dictionary={};var candidates:Array[RigidBody3D]=[]
	for body in bodies:
		if not _eligible(body):continue
		if local_focus.is_finite() and body.global_position.distance_to(local_focus)>100.:continue
		var cell:=_key(body.global_position)
		if not grid.has(cell):grid[cell]=[]
		grid[cell].append(body);candidates.append(body)
	var result:Array[RigidBody3D]=[];var result_center:=Vector3.ZERO;var best_score:=-INF;var best_count:=0;var best_median:=0.;var best_id:=""
	var stride:=maxi(1,ceili(float(candidates.size())/float(MAX_SEEDS)))
	for index in range(0,candidates.size(),stride):
		var body:=candidates[index]
		var near:Array[RigidBody3D]=[];var speeds:Array[float]=[];var center:=Vector3.ZERO
		var cell:=_key(body.global_position)
		for x in range(-1,2):
			for y in range(-1,2):
				for z in range(-1,2):
					for other in grid.get(cell+Vector3i(x,y,z),[]):
						if body.global_position.distance_squared_to(other.global_position)>CELL*CELL:continue
						near.append(other);speeds.append(other.linear_velocity.length());center+=other.global_position
		if near.size()<MIN_MEMBERS:continue
		center/=float(near.size())
		if center.x<front-110. or center.x>front+40.:continue
		speeds.sort();var n:=speeds.size();var middle:=int(n/2)
		var median:float=speeds[middle] if n%2==1 else (speeds[middle-1]+speeds[middle])*.5
		var score:=float(n)*median;var id:=str(body.name)
		if score>best_score or (is_equal_approx(score,best_score) and (n>best_count or (n==best_count and (median>best_median or (is_equal_approx(median,best_median) and id>best_id))))):
			result=near;result_center=center;best_score=score;best_count=n;best_median=median;best_id=id
	if result.size()>MAX_MEMBERS:
		result.sort_custom(func(a:RigidBody3D,b:RigidBody3D)->bool:
			var da:=a.global_position.distance_squared_to(result_center);var db:=b.global_position.distance_squared_to(result_center)
			return da<db if not is_equal_approx(da,db) else str(a.name)<str(b.name))
		result.resize(MAX_MEMBERS)
	result.sort_custom(func(a:RigidBody3D,b:RigidBody3D)->bool:return str(a.name)<str(b.name))
	return result
func _latch(bodies:Array[RigidBody3D],front:float,reason:String,focus:=Vector3(INF,INF,INF))->bool:
	var selection:=choose(bodies,front,focus)
	if selection.is_empty():return false
	members=selection;latched_ids.clear()
	for body in members:latched_ids.append(str(body.name))
	selection_serial+=1;selection_reason=reason;inactive_seconds=0.;return true
func _radius(body:RigidBody3D)->float:
	for child in body.get_children():
		if child is CollisionShape3D and child.shape is CylinderShape3D:
			return maxf(child.shape.radius,child.shape.height*.5)
	return .5
func _observe_members(bodies:Array[RigidBody3D])->Array[RigidBody3D]:
	var live:Array[RigidBody3D]=[]
	for body in members:
		if is_instance_valid(body) and body.visible and body in bodies and body.global_position.is_finite() and body.linear_velocity.is_finite():live.append(body)
	return live
func _measure(live:Array[RigidBody3D])->void:
	centroid=Vector3.ZERO;velocity=Vector3.ZERO;envelope=0.
	for body in live:centroid+=body.global_position;velocity+=body.linear_velocity
	centroid/=float(live.size());velocity/=float(live.size())
	for body in live:envelope=maxf(envelope,body.global_position.distance_to(centroid)+_radius(body))
func _safe_height(p:Vector3,height:Callable,margin:float)->Vector3:
	p.y=maxf(p.y,float(height.call(p.x,p.z))+margin);return p
func _fov_for_group(cam:Camera3D,live:Array[RigidBody3D])->float:
	var sz:=cam.get_viewport().get_visible_rect().size;var aspect:=maxf(1.,sz.x/maxf(1.,sz.y));var angle:=0.
	for body in live:
		var q:=cam.to_local(body.global_position);var radius:=_radius(body);var depth:=-q.z-radius
		if depth<=.3:return 82.
		angle=maxf(angle,atan((absf(q.y)+radius)/depth))
		angle=maxf(angle,atan((absf(q.x)+radius)/(depth*aspect)))
	return clampf(rad_to_deg(angle)*2.*1.18,50.,82.)
func step(camera:Camera3D,bodies:Array[RigidBody3D],front:float,dt_real:float,height:Callable)->bool:
	if not is_instance_valid(camera) or not height.is_valid():return false
	var dt:=clampf(dt_real,0.,.10);retry_remaining=maxf(0.,retry_remaining-dt)
	var live:=_observe_members(bodies);var moving:=0
	for body in live:
		if body.linear_velocity.length()>=5.:moving+=1
	if moving<2:inactive_seconds+=dt
	else:inactive_seconds=0.
	if members.is_empty() and retry_remaining<=0.:
		_latch(bodies,front,"manual_group_selection");retry_remaining=.6;live=_observe_members(bodies)
	elif inactive_seconds>=HOLD_REACQUIRE and retry_remaining<=0.:
		# No hit-driven changes. Only exhausted membership, local to last
		# actual centroid, and preserve the smooth camera state. No snap.
		_latch(bodies,front,"exhausted_membership_local",centroid);retry_remaining=.6;live=_observe_members(bodies)
	if live.is_empty():return false
	_measure(live)
	var center:=_safe_height(centroid,height,.35)
	if not active:
		filtered_center=center;last_center=center
		yaw=atan2(velocity.z,velocity.x) if Vector2(velocity.x,velocity.z).length()>.6 else 0.
		var old:=camera.global_position-center
		phase=atan2(old.z,old.x)-yaw
		active=true;elapsed=0.
	else:
		var goal:=atan2(velocity.z,velocity.x) if Vector2(velocity.x,velocity.z).length()>.6 else yaw
		yaw+=clampf(angle_difference(yaw,goal),-dt*.9,dt*.9)
	elapsed+=dt
	var movement:=(center-last_center).limit_length(maxf(2.,dt*90.))
	filtered_center=(filtered_center+movement).lerp(center,1.-exp(-dt*5.));last_center=center
	var angle:=yaw+phase+elapsed*TAU/18.
	var rise:=deg_to_rad(20.+18.*(.5+.5*sin(elapsed*TAU/12.)))
	var distance:=clampf(envelope*2.7+3.,12.,86.)
	var offset:=Vector3(cos(angle)*cos(rise),sin(rise),sin(angle)*cos(rise))*distance
	var target:=safety._safe_destination(camera,center,center+offset,height,1.0)
	var base:=camera.global_position+movement
	var correction:=(target-base)*(1.-exp(-dt*2.8))
	var next:=_safe_height(base+correction.limit_length(maxf(24.,distance*2.1)*dt),height,1.0)
	var travel:=next-camera.global_position
	if travel.length()>.02:
		var rq:=PhysicsRayQueryParameters3D.create(camera.global_position,next,1)
		var h:=camera.get_world_3d().direct_space_state.intersect_ray(rq)
		if not h.is_empty():next=_safe_height(h.position-travel.normalized(),height,1.0)
	camera.global_position=next
	var focus:=filtered_center+(velocity*.12).limit_length(3.)
	var direction:=focus-next
	if direction.length()>.1:
		var up:=Vector3.UP if absf(direction.normalized().dot(Vector3.UP))<.995 else Vector3.FORWARD
		var basis:=Basis.looking_at(direction,up)
		camera.global_basis=camera.global_basis.orthonormalized().slerp(basis,1.-exp(-dt*7.)).orthonormalized()
	desired_fov=_fov_for_group(camera,live)
	camera.fov=lerpf(camera.fov,desired_fov,1.-exp(-dt*3.0))
	camera_distance=next.distance_to(centroid)
	return true
func snapshot()->Dictionary:
	var valid:Array[String]=[]
	for body in members:
		if is_instance_valid(body) and body.visible:valid.append(str(body.name))
	return {"active":active,"selection_serial":selection_serial,"selection_reason":selection_reason,"latched_ids":latched_ids.duplicate(),"live_ids":valid,"centroid":LabTrace.vec(centroid),"velocity":LabTrace.vec(velocity),"envelope_m":envelope,"camera_distance_m":camera_distance,"desired_fov":desired_fov,"elapsed":elapsed}
