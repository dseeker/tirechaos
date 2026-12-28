class_name CameramanFormationBackend
extends RefCounted
## Opt-in adapter for the exact upstream Cameraman v0.2.0 runtime. The
## existing game remains the shot owner: virtual nodes never become a
## Camera3D or brain/output, and all solver bodies stay untouched.
const SOURCE_COMMIT:="abfabd2dd07f2547b009dc0aabdbf643ecb4b6a2"
const FLAG:="--camera-cameraman-formation"
const OFF_FLAG:="--no-camera-cameraman-formation"
var anchor:Node3D
var gaze:Node3D
var virtual_camera:CameramanCamera
var orbital:CameramanOrbitalFollow
var composer:CameramanRotationComposer
var probe:=SphereShape3D.new()
var active:=false
var orbit_samples:=0
var aim_samples:=0
var sweep_samples:=0
var sweep_limited:=0
var fallback_count:=0
var last_clear:=true
var has_clear_position:=false
var recovery_count:=0
var unresolved_count:=0
var last_raw_offset:=Vector3.ZERO
var last_position:=Vector3.ZERO
var last_focus:=Vector3.ZERO

static func requested(camera:Camera3D)->bool:
	var args:=OS.get_cmdline_user_args()
	if not FLAG in args or OFF_FLAG in args:return false
	var settings:=camera.get_node_or_null("/root/PlayerSettings")
	return not (is_instance_valid(settings) and bool(settings.values.get("reduce_motion",false)))

func reset()->void:
	active=false
	orbit_samples=0;aim_samples=0;sweep_samples=0;sweep_limited=0;fallback_count=0;last_clear=true
	has_clear_position=false;recovery_count=0;unresolved_count=0
	if is_instance_valid(virtual_camera):virtual_camera.previous_state_is_valid=false

func _ensure(camera:Camera3D)->bool:
	if is_instance_valid(virtual_camera):return is_instance_valid(anchor) and is_instance_valid(gaze)
	if not camera.is_inside_tree():return false
	anchor=Node3D.new();anchor.name="CameramanActualSubjectMarker";camera.add_child(anchor);anchor.top_level=true
	gaze=Node3D.new();gaze.name="CameramanActualGazeMarker";camera.add_child(gaze);gaze.top_level=true
	virtual_camera=CameramanCamera.new()
	virtual_camera.name="CameramanFormationVirtual"
	# Never register as a competing output or live camera. The existing
	# FormationDrone runs this actual upstream virtual pipeline explicitly.
	virtual_camera.visible=false
	virtual_camera.standby_update=CameramanVirtualCameraBase.StandbyUpdate.NEVER
	camera.add_child(virtual_camera);virtual_camera.top_level=true
	virtual_camera.tracking_target=anchor;virtual_camera.use_separate_look_at=true;virtual_camera.look_at_target=gaze
	orbital=CameramanOrbitalFollow.new()
	orbital.name="ThreeRingOrbit"
	orbital.orbit_style=CameramanOrbitalFollow.OrbitStyle.THREE_RING
	orbital.binding_mode=CameramanTargetTracker.BindingMode.WORLD_SPACE
	orbital.recentering_target=CameramanOrbitalFollow.RecenteringTarget.NONE
	orbital.vertical_axis.range=Vector2(-1.,1.)
	orbital.position_damping=Vector3.ZERO
	orbital.spline_curvature=.75
	virtual_camera.add_child(orbital)
	composer=CameramanRotationComposer.new()
	composer.name="RealScreenComposition"
	composer.damping=Vector2(.80,.72)
	composer.lookahead_enabled=false
	composer.composition.screen_position=Vector2(.5,.52)
	virtual_camera.add_child(composer)
	probe.radius=.16
	return true

func offset(camera:Camera3D,subject:Vector3,velocity:Vector3,angle:float,elapsed:float,near_distance:float,far_distance:float,real_dt:float)->Vector3:
	if not _ensure(camera):fallback_count+=1;return Vector3.INF
	anchor.global_position=subject
	# Genuine three-ring upstream orbit: a low pass, medium arc and higher
	# landscape reveal without lifting/rotating the physical tire.
	var excursion:=.5-.5*cos(elapsed*TAU/8.5)
	var near:=maxf(2.4,near_distance)
	var far:=maxf(near,far_distance)
	orbital.bottom_radius=lerpf(near,far*.66,excursion)
	orbital.bottom_height=maxf(.68,near*.22)
	orbital.center_radius=lerpf(near*1.25,far*.82,excursion)
	orbital.center_height=maxf(1.35,near*.54)
	orbital.top_radius=lerpf(near*1.55,far*.95,excursion)
	orbital.top_height=maxf(2.4,far*.64)
	# Upstream three-ring uses normalized vertical axis; no rigid body's
	# roll/yaw feeds the world-space tracking reference.
	orbital.horizontal_axis.set_value(90.0-rad_to_deg(angle))
	orbital.vertical_axis.set_value(.86*sin(elapsed*TAU/10.5+.35))
	gaze.global_position=subject+velocity.limit_length(far*.35)*.12
	virtual_camera.lens.fov_degrees=camera.fov
	virtual_camera.lens.near=camera.near;virtual_camera.lens.far=camera.far
	var viewport_size:=camera.get_viewport().get_visible_rect().size
	if viewport_size.y>0.:CameramanCameraState.aspect_ratio=viewport_size.x/viewport_size.y
	virtual_camera.update_state(Vector3.UP,real_dt)
	var state:=virtual_camera.get_state()
	if not is_instance_valid(state):fallback_count+=1;return Vector3.INF
	var p:=state.get_final_position()
	last_raw_offset=p-subject
	if not last_raw_offset.is_finite() or last_raw_offset.length()<.40:
		fallback_count+=1;return Vector3.INF
	orbit_samples+=1;active=true
	return last_raw_offset

func _shape_clear(camera:Camera3D,position:Vector3)->bool:
	var q:=PhysicsShapeQueryParameters3D.new();q.shape=probe
	q.transform=Transform3D(Basis.IDENTITY,position);q.collision_mask=1
	return camera.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()

func _floor(position:Vector3,height_query:Callable,margin:float)->Vector3:
	if height_query.is_valid():position.y=maxf(position.y,float(height_query.call(position.x,position.z))+margin)
	return position

# Record only positions independently confirmed clear by the actual query.
func _remember_clear(position:Vector3)->Vector3:
	last_clear=true;has_clear_position=true;last_position=position
	return position

func _subject_visible(camera:Camera3D,position:Vector3,margin:float)->bool:
	if not is_instance_valid(anchor):return false
	var origin:=anchor.global_position+Vector3.UP*minf(margin*.2,.2)
	if origin.distance_to(position)<margin*1.5:return false
	var ray:=PhysicsRayQueryParameters3D.create(origin,position,1)
	return camera.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _recover_blocked(camera:Camera3D,from:Vector3,to:Vector3,height_query:Callable,margin:float)->Vector3:
	# An overlapping start (streamed geometry, moved scenery or an unusual
	# subject reset) can make a regular Jolt cast return a fully blocked
	# endpoint. Only then seek a bounded sphere-clear recovery. Prefer a
	# previous verified pose or an escape on the real subject side, rather
	# than accepting a blocked result or jumping across a clear wall.
	fallback_count+=1
	var candidates:Array[Vector3]=[]
	if has_clear_position and last_position.distance_to(from)<=12.5:
		candidates.append(last_position)
	var toward:=Vector3.FORWARD
	if is_instance_valid(anchor):
		var delta:=anchor.global_position-to;delta.y=0.0
		if delta.length_squared()>.001:toward=delta.normalized()
	var side:=toward.cross(Vector3.UP).normalized()
	var directions:Array[Vector3]=[toward,Vector3.UP,side,-side,-toward,(toward+side).normalized(),(toward-side).normalized(),(-toward+side).normalized(),(-toward-side).normalized()]
	for radius:float in [2.7,5.4,10.8]:
		for direction in directions:candidates.append(to+direction*radius)
	var first_clear:=Vector3.INF
	for candidate in candidates:
		var position:=_floor(candidate,height_query,margin)
		if not position.is_finite() or position.distance_to(from)>12.5 or not _shape_clear(camera,position):continue
		if not first_clear.is_finite():first_clear=position
		if _subject_visible(camera,position,margin):
			recovery_count+=1
			return _remember_clear(position)
	if first_clear.is_finite():
		recovery_count+=1
		return _remember_clear(first_clear)
	# No finite clear result within the bounded recovery search. The caller
	# must keep its existing finite output instead of applying this sentinel.
	last_clear=false;unresolved_count+=1
	return Vector3.INF

func safe_travel(camera:Camera3D,from:Vector3,to:Vector3,height_query:Callable,margin:float)->Vector3:
	if not is_instance_valid(virtual_camera):return to
	var travel:=to-from
	if travel.length()<.001:
		if _shape_clear(camera,to):return _remember_clear(to)
		return _recover_blocked(camera,from,to,height_query,margin)
	var q:=PhysicsShapeQueryParameters3D.new();q.shape=probe
	q.collision_mask=1;q.transform=Transform3D(Basis.IDENTITY,from)
	var exclusions:Array[RID]=[]
	# Exact upstream RID-aware shape query; retain the existing game's
	# terrain-height and ray tests before this optional extra sphere check.
	var fraction:=CameramanPhysicsQueries.cast_shape_filtered(camera.get_world_3d().direct_space_state,q,from,travel,exclusions,func(_body:Node):return false)
	sweep_samples+=1
	var result:=_floor(from+travel*maxf(0.,fraction-.018) if fraction<.999 else to,height_query,margin)
	if fraction<.999:sweep_limited+=1
	last_clear=_shape_clear(camera,result)
	if not last_clear:
		for lift in [.18,.36,.72,1.35]:
			var raised:=_floor(result+Vector3.UP*float(lift),height_query,margin)
			if _shape_clear(camera,raised):
				result=raised;last_clear=true;break
		var previous:=_floor(from,height_query,margin)
		if not last_clear and _shape_clear(camera,previous):
			result=previous;last_clear=true
	if not last_clear:return _recover_blocked(camera,from,result,height_query,margin)
	return _remember_clear(result)

func aim(camera:Camera3D,position:Vector3,focus:Vector3,real_dt:float)->Basis:
	if not is_instance_valid(composer):return camera.global_basis
	# Safety may have adjusted the raw Cameraman body pose. Evaluate the
	# actual upstream AIM component again from the safe *output* position,
	# so it never composes against the rejected virtual camera point.
	var state:=CameramanCameraState.create_default()
	state.raw_position=position
	state.raw_orientation=camera.global_basis.orthonormalized().get_rotation_quaternion()
	state.reference_look_at=focus
	state.lens.fov_degrees=camera.fov
	state.lens.near=camera.near;state.lens.far=camera.far
	var size:=camera.get_viewport().get_visible_rect().size
	if size.y>0.:CameramanCameraState.aspect_ratio=size.x/size.y
	composer.mutate_camera_state(state,real_dt)
	var basis:=Basis(state.get_final_orientation()).orthonormalized()
	last_position=position;last_focus=focus;aim_samples+=1
	return basis

func snapshot()->Dictionary:
	return {"active":active,"source_commit":SOURCE_COMMIT,"orbit_samples":orbit_samples,"aim_samples":aim_samples,"sweep_samples":sweep_samples,"sweep_limited":sweep_limited,"fallback_count":fallback_count,"recovery_count":recovery_count,"unresolved_count":unresolved_count,"sphere_clear":last_clear,"raw_offset":LabTrace.vec(last_raw_offset),"safe_position":LabTrace.vec(last_position),"actual_focus":LabTrace.vec(last_focus),"body_component":"CameramanOrbitalFollow.THREE_RING","aim_component":"CameramanRotationComposer","collision_query":"CameramanPhysicsQueries.cast_shape_filtered"}
