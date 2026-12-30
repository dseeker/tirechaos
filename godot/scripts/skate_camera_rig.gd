class_name SkateCameraRig
extends RefCounted
## Human-operated ground skating mount: actual world metres, independent
## planar and vertical damped springs, no copying subject yaw/spin/bob.
const EYE_M:=.46
const DISTANCE_M:=4.8
# Explicit optional action profile: one physical distance for every tire,
# preserving the original fixed ground eye and scale perspective.
const ACTION_DISTANCE_M:=3.6
const ACTION_BLOCK_SECONDS:=.12
const ACTION_CLEAR_SECONDS:=.55
const FOCAL_MM:=18.0
const VERTICAL_FOV:=67.38
const CLEARANCE_M:=.30
var active:=false
var first_step:=true
var emergency_cuts:=0
var position:=Vector3.ZERO
var motion:=Vector3.ZERO
var forward:=Vector3.RIGHT
var last_velocity:=Vector3.ZERO
var focal:=Vector3.ZERO
var sway:=0.0
var safety_count:=0
var last:Dictionary={}
var probe:=SphereShape3D.new()
var action_effective:=false
var action_turn:=0.0
var action_blocked_time:=0.0
var action_base_clear_time:=0.0
var action_switch_cooldown:=0.0
var action_switches:=0
var action_center_clear:=true
var action_edge_clear:=true

static func comfort(cam:Camera3D)->bool:
	var settings:=cam.get_node_or_null("/root/PlayerSettings")
	return is_instance_valid(settings) and bool(settings.values.get("reduce_motion",false))

func reset()->void:
	active=false;first_step=true;motion=Vector3.ZERO;sway=0.0;last.clear();safety_count=0;emergency_cuts=0
	action_effective=false;action_turn=0.0;action_blocked_time=0.0;action_base_clear_time=0.0;action_switch_cooldown=0.0;action_switches=0;action_center_clear=true;action_edge_clear=true

func resume(cam:Camera3D)->void:
	position=cam.global_position;motion=Vector3.ZERO
	action_effective=action_requested() and not comfort(cam)
	focal=position-cam.global_basis.z*mount_distance()
	active=true;first_step=true

static func spring(current:float,speed:float,target:float,rate:float,dt:float)->Vector2:
	# Closed form critically damped spring, stable across frame rates.
	var error:=current-target
	var j:=speed+rate*error
	var fade:=exp(-rate*dt)
	return Vector2(target+(error+j*dt)*fade,(speed-rate*j*dt)*fade)

func terrain_y(cam:Camera3D,terrain:Node3D,provider:Callable,p:Vector3,reference:Vector3)->float:
	if provider.is_valid():return float(provider.call(p.x,p.z))
	if is_instance_valid(terrain):return GroundEyeCamera.height(terrain,p)
	# Flat/ramp standalone modes: actual static ground ray, not subject Y.
	var a:=Vector3(p.x,maxf(reference.y+18.0,20.0),p.z)
	var b:=Vector3(p.x,minf(reference.y-30.0,-30.0),p.z)
	var hit:=cam.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1))
	return hit.position.y if not hit.is_empty() else 0.0

func sphere_query(cam:Camera3D,p:Vector3,move:Vector3=Vector3.ZERO)->PhysicsShapeQueryParameters3D:
	probe.radius=.16
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=probe;q.transform=Transform3D(Basis.IDENTITY,p);q.motion=move;q.collision_mask=7
	q.collide_with_bodies=true;q.collide_with_areas=false
	return q

func visible(cam:Camera3D,terrain:Node3D,provider:Callable,p:Vector3,eye:Vector3)->bool:
	var origin:=p
	origin.y=maxf(origin.y,terrain_y(cam,terrain,provider,p,p)+.16)
	var space:=cam.get_world_3d().direct_space_state
	if not space.intersect_shape(sphere_query(cam,eye),1).is_empty():return false
	var q:=PhysicsRayQueryParameters3D.create(origin,eye,1);q.hit_back_faces=true
	if not space.intersect_ray(q).is_empty():return false
	if is_instance_valid(terrain) or provider.is_valid():
		for i in range(1,9):
			var k:=origin.lerp(eye,float(i)/9.0)
			if k.y<terrain_y(cam,terrain,provider,k,p)+.06:return false
	return true

static func action_requested()->bool:
	return not OS.has_feature("web") and ExperimentalFeatures.runtime_requested(&"skate_action_framing")

func mount_distance()->float:return ACTION_DISTANCE_M if action_effective else DISTANCE_M

func low_eye(cam:Camera3D,terrain:Node3D,provider:Callable,p:Vector3,heading:Vector3,turn:float=0.0)->Vector3:
	var h:=GroundEyeCamera.planar(heading)
	var eye:=p+(-h).rotated(Vector3.UP,deg_to_rad(50.0+turn))*mount_distance()
	eye.y=terrain_y(cam,terrain,provider,eye,p)+EYE_M
	return eye

func safe_alternative(cam:Camera3D,terrain:Node3D,provider:Callable,p:Vector3,heading:Vector3)->Dictionary:
	for turn in [0.0,-38.0,38.0,-50.0,-72.0,72.0,-120.0,130.0]:
		var eye:=low_eye(cam,terrain,provider,p,heading,turn)
		if visible(cam,terrain,provider,p,eye):return {"position":eye,"clear":true,"strategy":"azimuth"}
	var eye:=low_eye(cam,terrain,provider,p,heading)
	for extra in [.4,.9,1.8,3.8,6.0]:
		var candidate:=eye+Vector3.UP*float(extra)
		if visible(cam,terrain,provider,p,candidate):return {"position":candidate,"clear":true,"strategy":"lift"}
	return {"position":eye,"clear":false,"strategy":"unresolved"}

# Read actual terrain/prop sight only. Tire bodies are layer4 and
# deliberately excluded. Proxy center/edge rays are diagnostic bounds,
# not a claim that every real tire raster triangle is visible.
func _action_sight(cam:Camera3D,terrain:Node3D,provider:Callable,p:Vector3,eye:Vector3,radius:float)->Dictionary:
	var origin:=p
	origin.y=maxf(origin.y,terrain_y(cam,terrain,provider,p,p)+.16)
	var space:=cam.get_world_3d().direct_space_state
	var ray:=PhysicsRayQueryParameters3D.create(origin,eye,3)
	ray.hit_from_inside=true;ray.hit_back_faces=true
	var center:=space.intersect_ray(ray).is_empty()
	var upper:=origin+Vector3.UP*minf(radius*.55,.85)
	var edge:=PhysicsRayQueryParameters3D.create(upper,eye,3)
	edge.hit_from_inside=true;edge.hit_back_faces=true
	return {"center":center,"edge":space.intersect_ray(edge).is_empty()}

func _action_target(cam:Camera3D,terrain:Node3D,provider:Callable,p:Vector3,heading:Vector3,lead:Vector3,turn:float)->Vector3:
	var eye:=low_eye(cam,terrain,provider,p,heading,turn)+lead
	eye.y=terrain_y(cam,terrain,provider,eye,p)+EYE_M
	return eye

func _action_preferred(cam:Camera3D,terrain:Node3D,provider:Callable,p:Vector3,heading:Vector3,lead:Vector3,radius:float,dt:float)->Vector3:
	# Prop occlusion influences the desired inertial spring mount only.
	# It NEVER enters the existing physical emergency-cut conditions.
	# Prefer a persistent azimuth over flickering between short impacts.
	action_switch_cooldown=maxf(0.,action_switch_cooldown-dt)
	var base:=_action_target(cam,terrain,provider,p,heading,lead,0.)
	var current:=_action_target(cam,terrain,provider,p,heading,lead,action_turn)
	var base_sight:=_action_sight(cam,terrain,provider,p,base,radius)
	var current_sight:=base_sight if absf(action_turn)<.001 else _action_sight(cam,terrain,provider,p,current,radius)
	var base_clear:bool=base_sight.center and base_sight.edge
	var current_clear:bool=current_sight.center and current_sight.edge
	action_base_clear_time=action_base_clear_time+dt if base_clear else 0.
	action_blocked_time=0. if current_clear else action_blocked_time+dt
	if absf(action_turn)>.001 and action_base_clear_time>=ACTION_CLEAR_SECONDS and action_switch_cooldown<=0. and visible(cam,terrain,provider,p,base):
		action_turn=0.;action_switch_cooldown=.40;action_switches+=1;action_blocked_time=0.
		return base
	if action_blocked_time>=ACTION_BLOCK_SECONDS and action_switch_cooldown<=0.:
		var turns:Array[float]=[0.,-28.,28.,-52.,52.,-80.,80.,-115.,115.]
		turns.sort_custom(func(a:float,b:float):
			var da:=absf(a-action_turn);var db:=absf(b-action_turn)
			return a<b if is_equal_approx(da,db) else da<db)
		for turn in turns:
			if absf(turn-action_turn)<.001:continue
			var candidate:=_action_target(cam,terrain,provider,p,heading,lead,turn)
			var horizontal:=Vector2(candidate.x-p.x,candidate.z-p.z).length()
			if horizontal<maxf(1.6,radius+.35) or horizontal>11. or not visible(cam,terrain,provider,p,candidate):continue
			var sight:=_action_sight(cam,terrain,provider,p,candidate,radius)
			if not sight.center or not sight.edge:continue
			action_turn=turn;action_switch_cooldown=.40;action_switches+=1;action_blocked_time=0.;action_base_clear_time=0.
			return candidate
	return current

func action_snapshot()->Dictionary:
	return {"requested":action_requested(),"effective":action_effective,"fixed_distance_m":mount_distance(),"fixed_eye_m":EYE_M,"desired_turn_deg":action_turn,"occlusion_seconds":action_blocked_time,"clear_return_seconds":action_base_clear_time,"azimuth_changes":action_switches,"prop_ray_measured":action_effective,"actual_center_prop_ray_clear":action_center_clear if action_effective else null,"actual_upper_prop_ray_clear":action_edge_clear if action_effective else null}

func step(cam:Camera3D,p:Vector3,v:Vector3,dt0:float,terrain:Node3D=null,provider:Callable=Callable(),comfort:bool=false,subject_radius:float=.4)->void:
	if not p.is_finite() or not v.is_finite():return
	var dt:=clampf(dt0,.001,.12)
	var enabled_now:=action_requested() and not comfort
	if action_effective!=enabled_now:
		action_effective=enabled_now;action_turn=0.;action_blocked_time=0.;action_base_clear_time=0.;action_switch_cooldown=0.
	var flat_v:=Vector3(v.x,0.0,v.z)
	var heading:=GroundEyeCamera.planar(flat_v) if flat_v.length()>.8 else forward
	if not active:forward=heading
	else:
		var old:=atan2(forward.z,forward.x);var next:=atan2(heading.z,heading.x)
		var a:=lerp_angle(old,next,1.0-exp(-dt*(5.2 if not comfort else 7.0)))
		forward=Vector3(cos(a),0,sin(a))
	var side:=forward.cross(Vector3.UP).normalized()
	var lateral_accel:=(flat_v-last_velocity).dot(side)/maxf(dt,.01)
	last_velocity=flat_v
	var target_sway:=clampf(-lateral_accel*.006,-.17,.17) if not comfort else 0.0
	sway=lerpf(sway,target_sway,1.0-exp(-dt*5.0))
	var desired:=low_eye(cam,terrain,provider,p,forward)
	var lead:=flat_v*(.12 if not comfort else .15)+side*sway
	desired+=lead
	desired.y=terrain_y(cam,terrain,provider,desired,p)+EYE_M
	if action_effective:desired=_action_preferred(cam,terrain,provider,p,forward,lead,subject_radius,dt)
	if not active:
		var initial:=safe_alternative(cam,terrain,provider,p,forward)
		position=initial.position;motion=Vector3.ZERO;focal=p;active=true
	var old_pos:=position
	# Independent horizontal and vertical response, ground target ignores
	# tire Y and angular velocity even during actual airborne bounces.
	var x:=spring(position.x,motion.x,desired.x,10.0,dt)
	var z:=spring(position.z,motion.z,desired.z,10.0,dt)
	var candidate:=Vector3(x.x,position.y,z.x)
	motion.x=x.y;motion.z=z.y
	var floor_y:=terrain_y(cam,terrain,provider,candidate,p)
	var previous_floor:=terrain_y(cam,terrain,provider,old_pos,p)
	# Feed the real ground's planar-height change into the independent
	# vertical spring, rather than letting it lag metres above a steep
	# descent. Bound discontinuous drop/ledge changes, so no terrain snap.
	# This is independent of tire Y, bob or airborne velocity.
	var planar_step:=Vector2(candidate.x-old_pos.x,candidate.z-old_pos.z).length()
	var limit:=maxf(.22,planar_step*2.1)
	var feed:=clampf(floor_y-previous_floor,-limit,limit)
	var relative_eye:=position.y-previous_floor
	var vertical_rate:=13.0 if relative_eye>1.10 else (8.0 if comfort else 6.0)
	var y:=spring(position.y+feed,motion.y,floor_y+EYE_M,vertical_rate,dt)
	candidate.y=maxf(y.x,floor_y+CLEARANCE_M)
	motion.y=y.y if candidate.y==y.x else maxf(0.0,y.y)
	var strategy:="spring"
	var safety:=false
	# Swept 16cm camera sphere, not merely a line to the subject. Prevent
	# actual geometry tunnelling; do not make a radius-normalized mount.
	var space:=cam.get_world_3d().direct_space_state
	var displacement:=candidate-old_pos
	if displacement.length()>.01:
		var sweep:=space.cast_motion(sphere_query(cam,old_pos,displacement))
		if sweep.size()>=2 and sweep[0]<.999:
			var limited:=old_pos+displacement*maxf(0.0,sweep[0]-.03)
			limited.y=maxf(limited.y,terrain_y(cam,terrain,provider,limited,p)+CLEARANCE_M)
			candidate=limited;motion*=.35;safety=true;strategy="swept"
	# If inertial lag loses the real subject or enters geometry, a bounded
	# lower-eye alternative restores sight. Abrupt reset is exceptional.
	var horizontal_distance:=Vector2(candidate.x-p.x,candidate.z-p.z).length()
	if horizontal_distance>11.0 or horizontal_distance<maxf(1.6,subject_radius+.35) or not visible(cam,terrain,provider,p,candidate):
		var alternative:=safe_alternative(cam,terrain,provider,p,forward)
		if alternative.clear:
			safety=true
			var target:Vector3=alternative.position
			# Preserve a continuous camera operator path where a physical
			# obstacle allows it. Moving tires may pass near the camera;
			# no per-hit focus changes or routine hard teleports.
			var bound:=maxf(.22,(flat_v.length()+9.0)*dt)
			var approach:=old_pos.move_toward(target,bound)
			approach.y=maxf(approach.y,terrain_y(cam,terrain,provider,approach,p)+CLEARANCE_M)
			var safe_sweep:=space.cast_motion(sphere_query(cam,old_pos,approach-old_pos))
			if not first_step and safe_sweep.size()>=2 and safe_sweep[0]>.98 and visible(cam,terrain,provider,p,approach):
				candidate=approach;motion*=.35;strategy="bounded_"+str(alternative.strategy)
			elif not first_step and visible(cam,terrain,provider,p,candidate):
				motion*=.45;strategy="bounded_hold"
			else:
				# Actual initial mount or blocked geometry with no safe
				# continuous eye. Mark emergency correction, not a cut
				# caused by the contact/score/audio event itself.
				candidate=target;motion=Vector3.ZERO;strategy="initial_mount" if first_step else "emergency_"+str(alternative.strategy)
				emergency_cuts+=int(not first_step)
		else:
			safety=true;strategy="bounded_unresolved"
	if not space.intersect_shape(sphere_query(cam,candidate),1).is_empty():
		safety=true;strategy="sphere_overlap_guard"
		if space.intersect_shape(sphere_query(cam,old_pos),1).is_empty():candidate=old_pos
		else:
			emergency_cuts+=int(not first_step)
			for lift in [.4,.8,1.4,2.4,4.0,7.0]:
				var lifted:=candidate+Vector3.UP*float(lift)
				if space.intersect_shape(sphere_query(cam,lifted),1).is_empty():candidate=lifted;break
		motion=Vector3.ZERO
	if safety:safety_count+=1
	first_step=false
	position=candidate
	cam.global_position=position
	var target_focus:=p+flat_v*minf(.022,.55/maxf(.1,flat_v.length()))
	focal=focal.lerp(target_focus,1.0-exp(-dt*12.0))
	var aim:=focal-position
	if aim.length()>.1:
		cam.look_at(focal,Vector3.UP if absf(aim.normalized().dot(Vector3.UP))<.995 else forward)
	if not cam.is_position_in_frustum(p):
		focal=p
		var direct:=p-position
		if direct.length()>.1:cam.look_at(p,Vector3.UP if absf(direct.normalized().dot(Vector3.UP))<.995 else forward)
	last={"active":true,"position":LabTrace.vec(position),"ground_eye_m":position.y-terrain_y(cam,terrain,provider,position,p),"desired_ground_eye_m":EYE_M,"horizontal_m":Vector2(position.x-p.x,position.z-p.z).length(),"ground_feed_m":feed,"camera_vertical_delta_m":position.y-old_pos.y,"camera_vertical_speed_mps":motion.y,"tire_vertical_speed_mps":v.y,"sway_m":sway,"strategy":strategy,"safety":safety,"safety_count":safety_count,"emergency_cuts":emergency_cuts,"camera_step_m":position.distance_to(old_pos),"framed":cam.is_position_in_frustum(p),"camera_sphere_clear":space.intersect_shape(sphere_query(cam,position),1).is_empty()}

	if action_effective:
		var sight:=_action_sight(cam,terrain,provider,p,position,subject_radius)
		action_center_clear=sight.center;action_edge_clear=sight.edge
		last["action_framing"]=action_snapshot()

func snapshot()->Dictionary:return last.duplicate()
