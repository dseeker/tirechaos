class_name FormationDrone
extends RefCounted
## Pure camera controller. Continuous real-time flight around a physical
## subject, no impacts, score events, time-scale or body writes.
const PERIOD:=14.0
var active:=false
var elapsed:=0.0
var yaw:=0.0
var phase:=0.0
var last_subject:=Vector3.ZERO
var filtered_subject:=Vector3.ZERO
var last_offset:=Vector3.ZERO
var measured_distance:=0.0
var elevation_deg:=0.0
var in_front:=0.0
var cameraman:=CameramanFormationBackend.new()
var backend_active:=false
var camera_safety_rejected:=false

func stop() -> void:
	active=false
	backend_active=false
	camera_safety_rejected=false
	cameraman.reset()

func _height_safe(p:Vector3,height_query:Callable,margin:float)->Vector3:
	if height_query.is_valid():
		p.y=maxf(p.y,float(height_query.call(p.x,p.z))+margin)
	return p

func _safe_destination(camera:Camera3D,subject:Vector3,dest:Vector3,height_query:Callable,margin:float) -> Vector3:
	dest=_height_safe(dest,height_query,margin)
	var origin:=subject+Vector3.UP*minf(margin*.2,.2)
	if height_query.is_valid():
		# Terrain sampling also works where landscape collider chunks are
		# not yet streamed. Lift gently clear of intervening slopes.
		var lift:=0.0
		for i in range(1,9):
			var t:=float(i)/9.0
			var q:=origin.lerp(dest,t)
			lift=maxf(lift,(float(height_query.call(q.x,q.z))+.06-q.y)/t)
		dest.y+=maxf(0.0,lift)
	var query:=PhysicsRayQueryParameters3D.create(origin,dest,1)
	var hit:=camera.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var direction:Vector3=(dest-origin).normalized()
		var candidate:Vector3=hit.position-direction*margin
		candidate=_height_safe(candidate,height_query,margin)
		if candidate.distance_to(subject)>margin*1.5:dest=candidate
	return dest

func step(camera:Camera3D,subject:Vector3,velocity:Vector3,radius:float,real_dt:float,height_query:Callable=Callable(),view_scale:float=1.0) -> void:
	if not is_instance_valid(camera) or not subject.is_finite() or not velocity.is_finite():return
	var dt:=clampf(real_dt,0.0,.10)
	var r:=maxf(.12,radius)
	var scale:=clampf(view_scale,.65,4.0)
	var horizontal:=Vector2(velocity.x,velocity.z)
	if not active:
		elapsed=0.0
		yaw=atan2(velocity.z,velocity.x) if horizontal.length()>.6 else 0.0
		var initial:=camera.global_position-subject
		phase=atan2(initial.z,initial.x)-yaw
		last_subject=subject
		filtered_subject=subject
		last_offset=initial
		active=true
	elif horizontal.length()>.6:
		# A bounce or reversal cannot instantly whip the formation around.
		var goal:=atan2(velocity.z,velocity.x)
		var difference:=angle_difference(yaw,goal)
		yaw+=clampf(difference,-dt*1.65,dt*1.65)
	elapsed+=dt
	var angle:=yaw+phase+elapsed*TAU/PERIOD
	var near_distance:=maxf(2.4,r*7.0)*scale
	var far_distance:=maxf(7.5,r*17.0)*scale
	var excursion:=.5-.5*cos(elapsed*TAU/8.5)
	var distance:=lerpf(near_distance,far_distance,excursion)
	var elevation:=deg_to_rad(13.0+38.0*(.5+.5*sin(elapsed*TAU/10.5+.35)))
	var desired_offset:=Vector3(cos(angle)*cos(elevation),sin(elevation),sin(angle)*cos(elevation))*distance
	backend_active=CameramanFormationBackend.requested(camera)
	if backend_active:
		var authored:=cameraman.offset(camera,subject,velocity,angle,elapsed,near_distance,far_distance,dt)
		if authored.is_finite():desired_offset=authored
		else:backend_active=false
	var movement:=subject-last_subject
	# Track actual continuous subject travel without world-space lag. A
	# recycled storm body/new trial must not teleport the drone.
	if movement.length()>maxf(2.0,dt*250.0):movement=Vector3.ZERO
	last_subject=subject
	filtered_subject=(filtered_subject+movement).lerp(subject,1.0-exp(-dt*8.0))
	var margin:=maxf(.45,r*.4)
	var target:=_safe_destination(camera,subject,subject+desired_offset,height_query,margin)
	var base:=camera.global_position+movement
	var correction:Vector3=(target-base)*(1.0-exp(-dt*3.2))
	correction=correction.limit_length(maxf(8.0,far_distance*1.4)*dt)
	var next:=_height_safe(base+correction,height_query,margin)
	# Avoid moving the camera through a terrain wall during a smooth orbit.
	var travel:=next-camera.global_position
	if travel.length()>.02:
		var ray:=PhysicsRayQueryParameters3D.create(camera.global_position,next,1)
		var hit:=camera.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			next=_height_safe(hit.position-travel.normalized()*margin,height_query,margin)
	camera_safety_rejected=false
	if backend_active:
		var safe:=cameraman.safe_travel(camera,camera.global_position,next,height_query,margin)
		if safe.is_finite():next=safe
		else:
			# An impossible local escape must never write an invalid or known
			# blocked new pose. Keep finite output and retry next real frame.
			camera_safety_rejected=true;backend_active=false;next=camera.global_position
	camera.global_position=next
	# Smooth orientation too, not just position. Aim space moves with the
	# actual body; modest lead leaves room for its motion.
	var lead:=velocity.limit_length(distance*.35)*.12
	var target_focus:=filtered_subject+lead
	var direction:=target_focus-next
	if direction.length()>.1:
		var up:=Vector3.UP if absf(direction.normalized().dot(Vector3.UP))<.995 else Vector3.FORWARD
		var basis:=Basis.looking_at(direction,up)
		camera.global_basis=cameraman.aim(camera,next,target_focus,dt) if backend_active else camera.global_basis.orthonormalized().slerp(basis,1.0-exp(-dt*8.2)).orthonormalized()
	last_offset=next-subject
	measured_distance=last_offset.length()
	elevation_deg=rad_to_deg(atan2(last_offset.y,Vector2(last_offset.x,last_offset.z).length()))
	in_front=last_offset.dot(Vector3(cos(yaw),0,sin(yaw)))

# Some game modes apply a second readability/LOS correction after the
# formation controller. The actual optional output must remain sphere-safe
# after that correction as well, not merely at the earlier virtual pose.
func reconcile_final_eye(camera:Camera3D,from:Vector3,to:Vector3,height_query:Callable,margin:float)->Vector3:
	if not backend_active and not camera_safety_rejected:return to
	if from==to and not camera_safety_rejected:return to
	var safe:=cameraman.safe_travel(camera,from,to,height_query,margin)
	if safe.is_finite():
		backend_active=true;camera_safety_rejected=false
		last_offset=safe-last_subject;measured_distance=last_offset.length()
		elevation_deg=rad_to_deg(atan2(last_offset.y,Vector2(last_offset.x,last_offset.z).length()))
		in_front=last_offset.dot(Vector3(cos(yaw),0,sin(yaw)))
		return safe
	backend_active=false;camera_safety_rejected=true
	return from

func snapshot()->Dictionary:
	var result:Dictionary={"active":active,"seconds":elapsed,"distance_m":measured_distance,"elevation_deg":elevation_deg,"ahead_m":in_front,"backend":"cameraman" if backend_active else "legacy","cameraman":cameraman.snapshot() if backend_active else {}}
	# Preserve the legacy/ordinary output schema unless a real optional
	# safety rejection happens. Never report the rejected output as clear.
	if camera_safety_rejected:
		result["camera_safety_rejected"]=true
		result["cameraman_rejected"]=cameraman.snapshot()
	return result
