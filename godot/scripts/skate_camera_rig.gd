class_name SkateCameraRig
extends RefCounted
## Human-operated ground skating mount: actual world metres, independent
## planar and vertical damped springs, no copying subject yaw/spin/bob.
const EYE_M:=.46
const DISTANCE_M:=4.8
const FOCAL_MM:=18.0
const VERTICAL_FOV:=67.38
const CLEARANCE_M:=.30
const HANDHELD_EYE_M:=.68
const HANDHELD_DISTANCE_M:=3.25
# Revised held intimate skate framing for all ordinary tires, never radius-scaled.
const HANDHELD_CLOSE_DISTANCE_M:=2.25
# Optional common physical operator clearance, not tire/terrain scaling.
const HANDHELD_STANDOFF_DISTANCE_M:=2.35
const HANDHELD_STANDOFF_FLAG:=&"skate_standoff_review"
const INTIMATE_DISTANCE_M:=1.85
const INTIMATE_FLAG:=&"skate_intimate_mount_review"
const MINIMUM_FIT_FLAG:=&"skate_minimum_oversize_fit_review"
const HANDHELD_OVERSIZE_RADIUS_M:=.80 # Conservative large carcass clearance class; ordinary catalog radius <= .7025m.
const HANDHELD_OVERSIZE_FIT:=2.25
const HANDHELD_OVERSIZE_HEADING_SPEED:=1.6
const HANDHELD_SPHERE_M:=.22
const HANDHELD_MARGIN_M:=.32
const HANDHELD_FLAG:=&"skate_handheld_review"
const SWEPT_BYPASS_FLAG:=&"skate_swept_sidestep_review"
const AIRBORNE_FRAME_FLAG:=&"skate_airborne_frame_review"
const REACHABLE_RETURN_FLAG:=&"skate_reachable_return_review"
const READY_FLAG:=&"skate_ready_operator_review"
const HIGH_EYE_FEED_FLAG:=&"skate_high_eye_feed_review"
const HIGH_EYE_SETTLE_S:=1.0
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
var handheld_initialized:=false
var handheld_age:=0.0
var handheld_yaw:=0.0
var handheld_pitch:=0.0
var handheld_roll:=0.0
var handheld_focus:=Vector3.ZERO
var handheld_range_m:=HANDHELD_DISTANCE_M
var handheld_ordinary_range_m:=HANDHELD_CLOSE_DISTANCE_M
var ready_primed:=false
var handheld_bypass_side:=0.
var handheld_bypass_steps:=0
var handheld_bypass_direction:=Vector3.ZERO
var handheld_bypass_clear_steps:=0
var retained_return_pending:=false
var retained_return_active:=false
var retained_return_turn_deg:=0.
var high_eye_settle_age:=-1.0

static func handheld_enabled()->bool:
	return ExperimentalFeatures.runtime_requested(HANDHELD_FLAG)

static func ordinary_range()->float:
	if ExperimentalFeatures.runtime_requested(INTIMATE_FLAG):return INTIMATE_DISTANCE_M
	return HANDHELD_STANDOFF_DISTANCE_M if ExperimentalFeatures.runtime_requested(HANDHELD_STANDOFF_FLAG) else HANDHELD_CLOSE_DISTANCE_M

static func minimum_fit_enabled(radius:float)->bool:
	return radius>HANDHELD_OVERSIZE_RADIUS_M and radius<=1.45 and ExperimentalFeatures.runtime_requested(MINIMUM_FIT_FLAG)

static func ready_enabled()->bool:
	return handheld_enabled() and ExperimentalFeatures.runtime_requested(READY_FLAG)

static func comfort(cam:Camera3D)->bool:
	var settings:=cam.get_node_or_null("/root/PlayerSettings")
	return is_instance_valid(settings) and bool(settings.values.get("reduce_motion",false))

func reset()->void:
	high_eye_settle_age=-1.0
	ready_primed=false;handheld_bypass_side=0.;handheld_bypass_steps=0;handheld_bypass_direction=Vector3.ZERO;handheld_bypass_clear_steps=0;retained_return_pending=false;retained_return_active=false;retained_return_turn_deg=0.
	active=false;first_step=true;motion=Vector3.ZERO;sway=0.0;last.clear();safety_count=0;emergency_cuts=0
	handheld_initialized=false;handheld_age=0.0;handheld_roll=0.0;handheld_range_m=HANDHELD_DISTANCE_M

func resume(cam:Camera3D)->void:
	high_eye_settle_age=-1.0
	ready_primed=false;handheld_bypass_side=0.;handheld_bypass_steps=0;handheld_bypass_direction=Vector3.ZERO;handheld_bypass_clear_steps=0;retained_return_pending=false;retained_return_active=false;retained_return_turn_deg=0.
	position=cam.global_position;motion=Vector3.ZERO
	focal=position-cam.global_basis.z*DISTANCE_M
	active=true;first_step=true
	handheld_initialized=false;handheld_range_m=HANDHELD_DISTANCE_M

func resume_reachable_return(cam:Camera3D)->void:
	resume(cam)
	retained_return_pending=ExperimentalFeatures.runtime_requested(REACHABLE_RETURN_FLAG)

# Only an actual ordinary standalone trial initial release arms this.
# Existing terrain spring feed remains exact for the grounded operator.
func begin_initial_high_eye_settle(cam:Camera3D,provider:Callable,p:Vector3,radius:float,comfort:bool)->void:
	high_eye_settle_age=-1.0
	if not ExperimentalFeatures.runtime_requested(HIGH_EYE_FEED_FLAG) or not handheld_enabled() or radius>HANDHELD_OVERSIZE_RADIUS_M or comfort:return
	if cam.global_position.y-terrain_y(cam,null,provider,cam.global_position,p)>HANDHELD_EYE_M+.65:
		high_eye_settle_age=0.0

static func high_eye_positive_feed(feed:float,eye_y:float,old_ground:float,new_ground:float)->float:
	# A spectator-height eye already clears the entire actual ground
	# rise. Don't inherit the terrain's positive height step as a bob
	# during the initial settling spring. Full near-ground/descending
	# feed and the existing actual envelope/sweeps remain authoritative.
	if feed<=0.:return feed
	var excess:=eye_y-maxf(old_ground,new_ground)-HANDHELD_EYE_M
	return feed*(1.-smoothstep(.15,.65,excess))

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

func low_eye(cam:Camera3D,terrain:Node3D,provider:Callable,p:Vector3,heading:Vector3,turn:float=0.0)->Vector3:
	var h:=GroundEyeCamera.planar(heading)
	var eye:=p+(-h).rotated(Vector3.UP,deg_to_rad(50.0+turn))*DISTANCE_M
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

func step(cam:Camera3D,p:Vector3,v:Vector3,dt0:float,terrain:Node3D=null,provider:Callable=Callable(),comfort:bool=false,subject_radius:float=.4)->void:
	if not p.is_finite() or not v.is_finite():return
	if handheld_enabled():
		step_handheld(cam,p,v,dt0,terrain,provider,comfort,subject_radius)
		return
	var dt:=clampf(dt0,.001,.12)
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
	desired+=flat_v*(.12 if not comfort else .15)+side*sway
	desired.y=terrain_y(cam,terrain,provider,desired,p)+EYE_M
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

# The lens passes low over the real collision-height surface. The five-point
# envelope accounts for the footprint of the 22cm camera sphere and the
# wide near plane, not only the centre sample on an uphill bank.
func handheld_floor(cam:Camera3D,terrain:Node3D,provider:Callable,p:Vector3,reference:Vector3)->float:
	var height:=terrain_y(cam,terrain,provider,p,reference)
	for offset:Vector3 in [Vector3(.22,0,0),Vector3(-.22,0,0),Vector3(0,0,.22),Vector3(0,0,-.22)]:
		height=maxf(height,terrain_y(cam,terrain,provider,p+offset,reference))
	return height+HANDHELD_MARGIN_M

func handheld_query(p:Vector3,move:Vector3=Vector3.ZERO)->PhysicsShapeQueryParameters3D:
	probe.radius=HANDHELD_SPHERE_M
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=probe
	q.transform=Transform3D(Basis.IDENTITY,p)
	q.motion=move
	q.collision_mask=7
	q.collide_with_bodies=true
	q.collide_with_areas=false
	return q

func handheld_clear(cam:Camera3D,terrain:Node3D,provider:Callable,eye:Vector3,reference:Vector3)->bool:
	if not eye.is_finite() or eye.y<handheld_floor(cam,terrain,provider,eye,reference)-.001:return false
	return cam.get_world_3d().direct_space_state.intersect_shape(handheld_query(eye),1).is_empty()

func handheld_mount(cam:Camera3D,terrain:Node3D,provider:Callable,p:Vector3,heading:Vector3,turn:float=0.0,lift:float=0.0,distance_m:float=HANDHELD_DISTANCE_M)->Vector3:
	var h:=GroundEyeCamera.planar(heading)
	var eye:=p+(-h).rotated(Vector3.UP,deg_to_rad(50.0+turn))*distance_m
	eye.y=maxf(terrain_y(cam,terrain,provider,eye,p)+HANDHELD_EYE_M+lift,handheld_floor(cam,terrain,provider,eye,p))
	return eye

# An ordinary tire can be briefly far above or below the operator on a
# real ramp/cliff. Compute whether its conservative physical envelope
# fits between the bounded ground-biased pitch limits of the fixed lens.
# This is an actual vertical clearance exception, not size normalization.
func handheld_vertical_window(eye:Vector3,p:Vector3,subject_radius:float)->Dictionary:
	var delta:=p-eye
	var direct_pitch:=atan2(delta.y,Vector2(delta.x,delta.z).length())
	var half:=deg_to_rad(VERTICAL_FOV*.5)
	var extent:=asin(clampf(subject_radius*1.20/maxf(.05,delta.length()),0.,.98))
	var padding:=deg_to_rad(5.)
	var floor_pitch:=deg_to_rad(-27.)
	var ceiling_pitch:=deg_to_rad(15. if subject_radius>1. else 9.)
	var low:=maxf(floor_pitch,direct_pitch+extent-half+padding)
	var high:=minf(ceiling_pitch,direct_pitch-extent+half-padding)
	return {"possible":low<=high,"low":low,"high":high,"direct_pitch":direct_pitch,"angular_extent":extent}

func handheld_vertical_focus(eye:Vector3,p:Vector3,focus:Vector3,subject_radius:float)->Vector3:
	var w:=handheld_vertical_window(eye,p,subject_radius)
	if not w.possible:return focus
	var delta:=focus-eye
	if delta.length_squared()<.001:return focus
	var yaw:=atan2(delta.z,delta.x)
	var pitch:=clampf(atan2(delta.y,Vector2(delta.x,delta.z).length()),float(w.low),float(w.high))
	return eye+Vector3(cos(yaw)*cos(pitch),sin(pitch),sin(yaw)*cos(pitch))*delta.length()

func handheld_vertical_fit_range(cam:Camera3D,terrain:Node3D,provider:Callable,p:Vector3,heading:Vector3,anticipation:Vector3,subject_radius:float,nominal:float,turn:float=0.)->float:
	var distance:=nominal
	# No normal running distance change unless the real vertical envelope
	# cannot be contained at the ordinary fixed mounting point.
	for i in 25:
		var eye:=handheld_mount(cam,terrain,provider,p,heading,turn,0.,distance)+anticipation
		eye.y=maxf(terrain_y(cam,terrain,provider,eye,p)+HANDHELD_EYE_M,handheld_floor(cam,terrain,provider,eye,p))
		if bool(handheld_vertical_window(eye,p,subject_radius).possible):return distance
		distance=minf(12.,distance+.40)
	return distance

# The giant is not allowed to shrink or lift the camera operator. Only
# physically oversized carcasses get the minimum additional viewing range
# needed for their actual enclosing volume and bounded pitch. Normal and
# small tires retain the exact 3.25m mount, lens and ground height.
func handheld_fit_range(cam:Camera3D,terrain:Node3D,provider:Callable,p:Vector3,subject_radius:float,anticipation:Vector3,speed:float=0.)->float:
	var distance:=maxf(HANDHELD_DISTANCE_M,subject_radius*HANDHELD_OVERSIZE_FIT)
	var half:=deg_to_rad(clampf(cam.fov,40.,90.)*.5)
	var upper_limit:=deg_to_rad(15.)+half*.91
	var lower_limit:=deg_to_rad(-27.)-half*.91
	for i in 4:
		var eye:=handheld_mount(cam,terrain,provider,p,forward,0.,0.,distance)+anticipation
		eye.y=maxf(terrain_y(cam,terrain,provider,eye,p)+HANDHELD_EYE_M,handheld_floor(cam,terrain,provider,eye,p))
		var delta:=p-eye
		var elev:=atan2(delta.y,Vector2(delta.x,delta.z).length())
		var angular_radius:=asin(clampf((subject_radius*1.08)/maxf(.05,delta.length()),0.,.98))
		if elev+angular_radius<=upper_limit and elev-angular_radius>=lower_limit:break
		distance=minf(distance+subject_radius*.28,maxf(HANDHELD_DISTANCE_M,subject_radius*3.15))
	if minimum_fit_enabled(subject_radius):
		# Use the common physical operator position when a conservative
		# enclosing volume and bounded pitch actually fit. The original safe
		# giant distance is unchanged and remains the fallback if no clear
		# smaller real mount is available. The radii are not normalized.
		var size:=cam.get_viewport().get_visible_rect().size
		var horizontal_half:=atan(tan(deg_to_rad(VERTICAL_FOV*.5))*size.x/maxf(1.,size.y))
		var low:=maxf(ordinary_range(),subject_radius*2.15)
		for j in 18:
			var candidate_range:=minf(distance,low+float(j)*.12)
			var candidate:=handheld_mount(cam,terrain,provider,p,forward,0.,0.,candidate_range)+anticipation
			candidate.y=maxf(terrain_y(cam,terrain,provider,candidate,p)+HANDHELD_EYE_M,handheld_floor(cam,terrain,provider,candidate,p))
			var window:=handheld_vertical_window(candidate,p,subject_radius)
			if bool(window.possible) and float(window.angular_extent)<horizontal_half-deg_to_rad(6.) and handheld_clear(cam,terrain,provider,candidate,p) and visible(cam,terrain,provider,p,candidate):
				if handheld_return_ground_readable(cam,terrain,provider,p,candidate,forward,speed,subject_radius):return candidate_range
			if candidate_range>=distance-.001:break
	return distance

func handheld_find(cam:Camera3D,terrain:Node3D,provider:Callable,p:Vector3,heading:Vector3,old:Vector3,distance_m:float=HANDHELD_DISTANCE_M)->Dictionary:
	# Prefer a clear *nearby* side step over orbiting suddenly around a tire.
	# Every candidate uses actual collision and terrain, not a cosmetic cut.
	var best:=old
	var distance:=INF
	for lift:float in [0.0,.38,.85,1.5]:
		for turn:float in [0.0,-25.0,25.0,-50.0,50.0,-85.0,85.0,-115.0,115.0]:
			var q:=handheld_mount(cam,terrain,provider,p,heading,turn,lift,distance_m)
			if not handheld_clear(cam,terrain,provider,q,p) or not visible(cam,terrain,provider,p,q):continue
			var cost:=q.distance_to(old)+lift*1.6+absf(turn)*.012
			if cost<distance:distance=cost;best=q
		if is_finite(distance):break
	return {"position":best,"clear":is_finite(distance)}

func handheld_path(cam:Camera3D,terrain:Node3D,provider:Callable,reference:Vector3,old:Vector3,wanted:Vector3)->Dictionary:
	var space:=cam.get_world_3d().direct_space_state
	if not handheld_clear(cam,terrain,provider,old,reference):return {"clear":false,"position":old,"limited":true}
	var candidate:=wanted
	var move:=candidate-old
	var limited:=false
	if move.length()>.001:
		var sweep:=space.cast_motion(handheld_query(old,move))
		if sweep.size()>=2 and sweep[0]<.999:
			candidate=old+move*maxf(0.0,sweep[0]-.025)
			limited=true
	# A swept fraction may leave the near plane below the next terrain
	# bank. Do not repair by blindly raising the endpoint through a roof.
	if not handheld_clear(cam,terrain,provider,candidate,reference):return {"clear":true,"position":old,"limited":true}
	return {"clear":true,"position":candidate,"limited":limited}

# A sphere cast that repeatedly stops against a ramp shoulder is not
# a useful handheld path. Search a small physical tangent step, keeping
# the same eye spring and actual geometry checks. No target teleport or
# camera height scaling; keep a consistent side while sliding around it.
func handheld_swept_bypass(cam:Camera3D,terrain:Node3D,provider:Callable,p:Vector3,old:Vector3,goal:Vector3,blocked:Vector3,dt:float,speed:float,radius:float,bob:float)->Dictionary:
	var direction:=Vector3(goal.x-old.x,0.,goal.z-old.z)
	if direction.length_squared()<.0009:return {"clear":false,"position":blocked}
	direction=direction.normalized()
	var bound:=clampf((speed+3.)*dt,.025,.18)
	var step_m:=bound*.82
	var minimum:=maxf(1.7,radius+.46)
	var old_range:=Vector2(old.x-p.x,old.z-p.z).length()
	var best:=blocked
	var best_score:=INF
	var best_side:=handheld_bypass_side
	var base_movement:=blocked.distance_to(old)
	for turn:float in [0.,25.,-25.,50.,-50.,75.,-75.,100.,-100.,125.,-125.,150.,-150.,180.]:
		var move:=direction.rotated(Vector3.UP,deg_to_rad(turn))*step_m
		var candidate:=old+move
		var floor:=handheld_floor(cam,terrain,provider,candidate,p)
		var expected_eye:=terrain_y(cam,terrain,provider,candidate,p)+HANDHELD_EYE_M+bob
		candidate.y=maxf(floor,move_toward(old.y,expected_eye,bound*.55))
		if candidate.distance_to(old)>bound+.0001:continue
		if Vector2(candidate.x-p.x,candidate.z-p.z).length()<minf(old_range,minimum)-.001:continue
		var swept:=handheld_path(cam,terrain,provider,p,old,candidate)
		if not swept.clear:continue
		var q:Vector3=swept.position
		# Only take measurable progress beyond the blocked spring step.
		if q.distance_to(old)<maxf(step_m*.45,base_movement+.006):continue
		if not visible(cam,terrain,provider,p,q):continue
		var side:=signf(turn)
		var switch_cost:=.065 if side!=0. and handheld_bypass_side!=0. and side!=handheld_bypass_side else 0.
		var travel:=Vector3(q.x-old.x,0.,q.z-old.z).normalized()
		var continuity_cost:=.18*(1.-travel.dot(handheld_bypass_direction)) if handheld_bypass_direction.length_squared()>.5 else 0.
		var score:=q.distance_to(goal)+absf(turn)*.0003+switch_cost+continuity_cost+absf(q.y-expected_eye)*.25
		if score<best_score:best_score=score;best=q;best_side=side if side!=0. else handheld_bypass_side
	if is_finite(best_score):
		handheld_bypass_side=best_side
		var travel:=Vector3(best.x-old.x,0.,best.z-old.z).normalized()
		handheld_bypass_direction=handheld_bypass_direction.lerp(travel,.35).normalized() if handheld_bypass_direction.length_squared()>.5 else travel
		handheld_bypass_clear_steps=0
		handheld_bypass_steps+=1
		return {"clear":true,"position":best,"side":best_side}
	return {"clear":false,"position":blocked}

func handheld_recover(cam:Camera3D,terrain:Node3D,provider:Callable,p:Vector3,old:Vector3,distance_m:float=HANDHELD_DISTANCE_M)->Dictionary:
	# Called only when the current eye itself became unsafe, e.g. a rigid
	# object swept over it or a streaming tile arrived under it. Recover
	# locally rather than teleporting halfway round the tire.
	var base:=old
	base.y=maxf(base.y,handheld_floor(cam,terrain,provider,base,p))
	for lift:float in [0.0,.20,.45,.75,1.25,2.0,3.0]:
		for offset:Vector3 in [Vector3.ZERO,Vector3(.3,0,0),Vector3(-.3,0,0),Vector3(0,0,.3),Vector3(0,0,-.3),Vector3(.6,0,.6),Vector3(-.6,0,-.6)]:
			var candidate:=base+offset+Vector3.UP*lift
			candidate.y=maxf(candidate.y,handheld_floor(cam,terrain,provider,candidate,p))
			if handheld_clear(cam,terrain,provider,candidate,p):return {"clear":true,"position":candidate}
	var fallback:=handheld_find(cam,terrain,provider,p,forward,old,distance_m)
	if fallback.clear:return fallback
	# An enclosed eye can have no bounded repair. Keep a truthful unresolved
	# witness; never fake a clear collision or silently cut to a drone.
	return {"clear":false,"position":base}


# A critically damped Cartesian chase takes the chord when a massive tire
# reverses and the preferred azimuth turns around it. For oversized only,
# keep the physical operator outside the viewing arc and bound radial
# retreat and angular movement; never snap across the carcass.
func handheld_oversize_arc(p:Vector3,old:Vector3,wanted:Vector3,minimum:float,dt:float,speed:float)->Vector3:
	var previous:=Vector2(old.x-p.x,old.z-p.z)
	var next:=Vector2(wanted.x-p.x,wanted.z-p.z)
	if next.length()>=minimum:return wanted
	var old_dir:=previous.normalized()
	if old_dir.length_squared()<.5:old_dir=Vector2(-forward.x,-forward.z)
	var next_dir:=next.normalized()
	if next_dir.length_squared()<.5:next_dir=old_dir
	var angle:=old_dir.angle()+clampf(wrapf(next_dir.angle()-old_dir.angle(),-PI,PI),-dt*1.8,dt*1.8)
	var allowed_radius:=minf(minimum,previous.length()+maxf(.12,(speed+6.)*dt))
	var offset:=Vector2.from_angle(angle)*maxf(next.length(),allowed_radius)
	return Vector3(p.x+offset.x,wanted.y,p.z+offset.y)

# The first READY frame already seats the same physical operator that
# follows the run; no high/wide launch pose is fed into the spring.
# Actual aim changes only the camera heading, never simulated tire velocity.
func step_ready_handheld(cam:Camera3D,p:Vector3,aim:Vector3,dt:float,terrain:Node3D,provider:Callable,comfort:bool,subject_radius:float,initial_scene:bool)->void:
	var heading:=GroundEyeCamera.planar(aim)
	var old_eye:=cam.global_position
	if not handheld_initialized:
		forward=heading
		handheld_ordinary_range_m=ordinary_range()
		if initial_scene:
			var range_m:=handheld_ordinary_range_m
			if subject_radius>HANDHELD_OVERSIZE_RADIUS_M:
				range_m=handheld_fit_range(cam,terrain,provider,p,subject_radius,Vector3.ZERO)
			var eye:=handheld_mount(cam,terrain,provider,p,heading,0.,0.,range_m)
			if not handheld_clear(cam,terrain,provider,eye,p) or not visible(cam,terrain,provider,p,eye):
				var found:=handheld_find(cam,terrain,provider,p,heading,eye,range_m)
				if found.clear:eye=found.position
			if handheld_clear(cam,terrain,provider,eye,p) and visible(cam,terrain,provider,p,eye):
				# This is scene initialization, before the first actual READY
				# view; returning from a user-selected camera keeps swept easing.
				cam.global_position=eye
				cam.look_at(p,Vector3.UP)
	ready_primed=true
	step_handheld(cam,p,Vector3.ZERO,dt,terrain,provider,comfort,subject_radius,heading)
	var old_angle:=atan2(old_eye.z-p.z,old_eye.x-p.x)
	var actual_angle:=atan2(cam.global_position.z-p.z,cam.global_position.x-p.x)
	var target_eye:=handheld_mount(cam,terrain,provider,p,heading,0.,0.,handheld_range_m if subject_radius>HANDHELD_OVERSIZE_RADIUS_M else handheld_ordinary_range_m)
	last["ready_primed"]=true
	last["ready_actual_azimuth_deg"]=rad_to_deg(actual_angle)
	last["ready_target_azimuth_deg"]=rad_to_deg(atan2(target_eye.z-p.z,target_eye.x-p.x))
	last["ready_angular_speed_deg_s"]=0. if initial_scene else rad_to_deg(wrapf(actual_angle-old_angle,-PI,PI))/maxf(dt,.001)
	last["ready_ordinary_nominal_standoff_m"]=handheld_ordinary_range_m

# The reachable legacy return already chose a real lower-ground view.
# Retain that composition while the default side is physically blocked.
func handheld_return_ground_readable(cam:Camera3D,terrain:Node3D,provider:Callable,p:Vector3,eye:Vector3,heading:Vector3,speed:float,radius:float)->bool:
	if not is_instance_valid(terrain) or not cam.has_method("_grounded_return_ray_count"):return true
	var ahead:=p+heading*clampf(speed*.10,.45,2.1)
	var ground_focus:=terrain_y(cam,terrain,provider,ahead,p)+minf(.65,radius*.6+.22)
	var focus:=Vector3(ahead.x,lerpf(ground_focus,p.y,.74),ahead.z)
	return int(cam.call("_grounded_return_ray_count",terrain,eye,focus,p))>0

func step_handheld(cam:Camera3D,p:Vector3,v:Vector3,dt0:float,terrain:Node3D,provider:Callable,comfort:bool,subject_radius:float,ready_heading:Vector3=Vector3.ZERO)->void:
	var dt:=clampf(dt0,.001,.12)
	var flat_v:=Vector3(v.x,0.0,v.z)
	var oversized:=subject_radius>HANDHELD_OVERSIZE_RADIUS_M
	var ready_mode:=ready_heading.length_squared()>.5
	var heading:=GroundEyeCamera.planar(ready_heading) if ready_mode else (GroundEyeCamera.planar(flat_v) if flat_v.length()>(HANDHELD_OVERSIZE_HEADING_SPEED if oversized else .8) else forward)
	if not handheld_initialized:
		if not active:position=cam.global_position;motion=Vector3.ZERO
		forward=heading
		last_velocity=flat_v
		var looked:Vector3=-cam.global_basis.z
		handheld_yaw=atan2(looked.z,looked.x)
		handheld_pitch=atan2(looked.y,Vector2(looked.x,looked.z).length())
		handheld_focus=p
		handheld_ordinary_range_m=ordinary_range()
		handheld_range_m=maxf(HANDHELD_DISTANCE_M,subject_radius*HANDHELD_OVERSIZE_FIT) if subject_radius>HANDHELD_OVERSIZE_RADIUS_M else handheld_ordinary_range_m
		if minimum_fit_enabled(subject_radius):handheld_range_m=handheld_fit_range(cam,terrain,provider,p,subject_radius,Vector3.ZERO)
		if retained_return_pending and not oversized and not ready_mode:
			var old_offset:=Vector3(position.x-p.x,0.,position.z-p.z)
			var original_heading:=(-heading).rotated(Vector3.UP,deg_to_rad(50.))
			if old_offset.length_squared()>.1:
				retained_return_turn_deg=rad_to_deg(original_heading.signed_angle_to(old_offset.normalized(),Vector3.UP))
				retained_return_active=absf(retained_return_turn_deg)>.25
				handheld_range_m=maxf(handheld_range_m,old_offset.length())
			retained_return_pending=false
		handheld_initialized=true
		active=true
	else:
		var angle:=atan2(forward.z,forward.x)
		var wanted_heading:=atan2(heading.z,heading.x)
		angle=lerp_angle(angle,wanted_heading,1.0-exp(-dt*(3.3 if not comfort else 4.3)))
		forward=Vector3(cos(angle),0,sin(angle))
	var side:=forward.cross(Vector3.UP).normalized()
	var lateral_accel:=(flat_v-last_velocity).dot(side)/maxf(dt,.01)
	last_velocity=flat_v
	handheld_age+=dt
	var drift:=sin(handheld_age*2.7)*.055+sin(handheld_age*5.1+.7)*.025 if not comfort else 0.0
	sway=lerpf(sway,clampf(-lateral_accel*.013,-.27,.27)+drift if not comfort else 0.0,1.0-exp(-dt*3.4))
	# Anticipate only a bounded distance; the critically damped operator
	# follows with real lag instead of reproducing tire translation/spin.
	var advance:=minf(flat_v.length()*.23,3.8)
	var range_m:=handheld_ordinary_range_m
	var vertical_review:=not oversized and ExperimentalFeatures.runtime_requested(AIRBORNE_FRAME_FLAG)
	if vertical_review:
		var required_range:=handheld_vertical_fit_range(cam,terrain,provider,p,forward,forward*advance+side*sway,subject_radius,handheld_ordinary_range_m,retained_return_turn_deg if retained_return_active else 0.)
		if retained_return_active:required_range=maxf(required_range,handheld_range_m)
		if required_range>handheld_ordinary_range_m+.001 or handheld_range_m>handheld_ordinary_range_m+.001:
			# Retreat target reacts promptly to real edge risk; physical
			# camera movement still has the original swept damped springs.
			handheld_range_m=required_range if first_step else lerpf(handheld_range_m,required_range,1.0-exp(-dt*(12.0 if required_range>handheld_range_m else 2.4)))
			range_m=handheld_range_m
	if oversized:
		var fit_range:=handheld_fit_range(cam,terrain,provider,p,subject_radius,forward*advance+side*sway,flat_v.length())
		# Retreat promptly for a real top-edge risk, ease back in gently.
		handheld_range_m=lerpf(handheld_range_m,fit_range,1.0-exp(-dt*(6.0 if fit_range>handheld_range_m else 2.4)))
		range_m=handheld_range_m
	var turn:=retained_return_turn_deg if retained_return_active else 0.
	if retained_return_active and not oversized and not ready_mode:
		# Keep the physically reachable low handoff side until the ordinary
		# mount and full real swept path become clear, then ease azimuth.
		var original:=handheld_mount(cam,terrain,provider,p,forward,0.,0.,range_m)+forward*advance+side*sway
		original.y=maxf(terrain_y(cam,terrain,provider,original,p)+HANDHELD_EYE_M,handheld_floor(cam,terrain,provider,original,p))
		var original_path:=handheld_path(cam,terrain,provider,p,position,original)
		if original_path.clear and not original_path.limited and handheld_clear(cam,terrain,provider,original,p) and visible(cam,terrain,provider,p,original) and handheld_return_ground_readable(cam,terrain,provider,p,original,forward,flat_v.length(),subject_radius):
			var eased_turn:=move_toward(retained_return_turn_deg,0.,dt*45.)
			var trial:=handheld_mount(cam,terrain,provider,p,forward,eased_turn,0.,range_m)+forward*advance+side*sway
			trial.y=maxf(terrain_y(cam,terrain,provider,trial,p)+HANDHELD_EYE_M,handheld_floor(cam,terrain,provider,trial,p))
			var trial_path:=handheld_path(cam,terrain,provider,p,position,trial)
			if trial_path.clear and not trial_path.limited and handheld_clear(cam,terrain,provider,trial,p) and visible(cam,terrain,provider,p,trial) and handheld_return_ground_readable(cam,terrain,provider,p,trial,forward,flat_v.length(),subject_radius):
				retained_return_turn_deg=eased_turn;turn=eased_turn
				if absf(turn)<.25:retained_return_active=false;retained_return_turn_deg=0.;turn=0.
	var mount:=handheld_mount(cam,terrain,provider,p,forward,turn,0.,range_m)
	var desired:=mount+forward*advance+side*sway
	if retained_return_active:
		desired.y=maxf(terrain_y(cam,terrain,provider,desired,p)+HANDHELD_EYE_M,handheld_floor(cam,terrain,provider,desired,p))
		# Anticipation may not push the selected side into a raised obstacle.
		if not handheld_clear(cam,terrain,provider,desired,p) or not visible(cam,terrain,provider,p,desired) or not handheld_return_ground_readable(cam,terrain,provider,p,desired,forward,flat_v.length(),subject_radius):desired=mount
	var bob:=.027*sin(handheld_age*3.7)+.012*sin(handheld_age*6.3+.8) if not comfort else 0.0
	desired.y=maxf(terrain_y(cam,terrain,provider,desired,p)+HANDHELD_EYE_M+bob,handheld_floor(cam,terrain,provider,desired,p))
	var old_pos:=position
	var rate:=lerpf(6.6,10.0,clampf(flat_v.length()/25.0,0.0,1.0))
	if comfort:rate+=.7
	var x:=spring(position.x,motion.x,desired.x,rate,dt)
	var z:=spring(position.z,motion.z,desired.z,rate,dt)
	var candidate:=Vector3(x.x,position.y,z.x)
	motion.x=x.y;motion.z=z.y
	var oversize_arc_active:=false
	# READY aim turns may not cut a chord through any size of tire.
	var constrain_arc:=oversized or ready_mode
	var minimum_view_range:=maxf(subject_radius*2.15,range_m*.92) if constrain_arc else 0.
	if constrain_arc:
		var arc:=handheld_oversize_arc(p,old_pos,candidate,minimum_view_range,dt,flat_v.length())
		oversize_arc_active=arc.distance_squared_to(candidate)>.000001
		if oversize_arc_active:
			candidate=arc
			motion.x=lerpf(motion.x,(candidate.x-old_pos.x)/dt,.60)
			motion.z=lerpf(motion.z,(candidate.z-old_pos.z)/dt,.60)
	var floor_y:=terrain_y(cam,terrain,provider,candidate,p)
	var previous_floor:=terrain_y(cam,terrain,provider,old_pos,p)
	var planar_step:=Vector2(candidate.x-old_pos.x,candidate.z-old_pos.z).length()
	var feed:=clampf(floor_y-previous_floor,-maxf(.12,planar_step*1.7),maxf(.12,planar_step*1.7))
	var high_eye_receipt:Dictionary={}
	if high_eye_settle_age>=0.:
		if comfort or ready_mode or oversized or not ExperimentalFeatures.runtime_requested(HIGH_EYE_FEED_FLAG) or position.y-previous_floor<=HANDHELD_EYE_M+.20:
			high_eye_settle_age=-1.0
		else:
			var original_feed:=feed
			feed=high_eye_positive_feed(feed,position.y,previous_floor,floor_y)
			high_eye_receipt={"age_s":high_eye_settle_age,"original_feed_m":original_feed,"actual_feed_m":feed,"actual_old_ground_y":previous_floor,"actual_new_ground_y":floor_y,"actual_prior_eye_y":position.y}
			high_eye_settle_age+=dt
			if high_eye_settle_age>=HIGH_EYE_SETTLE_S:high_eye_settle_age=-1.0
	var y:=spring(position.y+feed,motion.y,floor_y+HANDHELD_EYE_M+bob,7.0 if comfort else 5.4,dt)
	candidate.y=maxf(y.x,handheld_floor(cam,terrain,provider,candidate,p))
	motion.y=y.y if candidate.y==y.x else maxf(0.0,y.y)
	var strategy:=("handheld_ready_arc" if ready_mode else "handheld_oversize_arc") if oversize_arc_active else "handheld_spring"
	var safety:=false
	var path:=handheld_path(cam,terrain,provider,p,old_pos,candidate)
	if path.clear:
		candidate=path.position
		if path.limited:
			strategy="handheld_swept_hold";safety=true;motion*=.35
			if not oversized and not ready_mode and ExperimentalFeatures.runtime_requested(SWEPT_BYPASS_FLAG):
				var bypass:=handheld_swept_bypass(cam,terrain,provider,p,old_pos,desired,candidate,dt,flat_v.length(),subject_radius,bob)
				if bypass.clear:
					candidate=bypass.position
					strategy="handheld_swept_bypass"
					motion=motion.lerp((candidate-old_pos)/dt,.7)
		elif handheld_bypass_side!=0. and ExperimentalFeatures.runtime_requested(SWEPT_BYPASS_FLAG):
			handheld_bypass_clear_steps+=1
			if handheld_bypass_clear_steps>=12:
				handheld_bypass_side=0.;handheld_bypass_direction=Vector3.ZERO;handheld_bypass_clear_steps=0
		var actual_range_m:=Vector2(candidate.x-p.x,candidate.z-p.z).length()
		if actual_range_m>12.0 or actual_range_m<maxf(1.7,subject_radius+.46) or not visible(cam,terrain,provider,p,candidate):
			# A blocked view is not reason for a cut. Try a nearby safe
			# azimuth, then move toward it with a swept bounded step.
			var alternative:=handheld_find(cam,terrain,provider,p,forward,old_pos,range_m)
			if alternative.clear:
				var bound:=maxf(.14,(flat_v.length()+6.0)*dt)
				var approach:=old_pos.move_toward(alternative.position,bound)
				if constrain_arc:approach=handheld_oversize_arc(p,old_pos,approach,minimum_view_range,dt,flat_v.length())
				approach.y=maxf(approach.y,handheld_floor(cam,terrain,provider,approach,p))
				var sidestep:=handheld_path(cam,terrain,provider,p,old_pos,approach)
				if sidestep.clear and not sidestep.limited and (not visible(cam,terrain,provider,p,candidate) or visible(cam,terrain,provider,p,sidestep.position)):
					candidate=sidestep.position;strategy="handheld_sidestep";safety=true;motion*=.40
			else:
				safety=true;strategy="handheld_occluded"
	else:
		# Current eye unsafe: actual recovery, not routine target framing.
		var recovered:=handheld_recover(cam,terrain,provider,p,old_pos,range_m)
		candidate=recovered.position
		strategy="handheld_recovery" if recovered.clear else "handheld_unresolved"
		safety=true;motion=Vector3.ZERO
		emergency_cuts+=int(not first_step)
	if safety:safety_count+=1
	first_step=false
	position=candidate
	cam.global_position=position
	# Look a little along the *ground route* rather than pinning the hub
	# to the centre of the frame. Airborne tire height may influence aim
	# but may not turn a ground-level camera into a sky-only shot.
	var ahead:=p+forward*clampf(flat_v.length()*.10,.45,2.1)
	var ground_focus:=terrain_y(cam,terrain,provider,ahead,p)+minf(.65,subject_radius*.6+.22)
	var focus_y:=lerpf(ground_focus,p.y,.74)
	var target_focus:=Vector3(ahead.x,focus_y,ahead.z)
	handheld_focus=handheld_focus.lerp(target_focus,1.0-exp(-dt*5.0))
	var aim:=handheld_focus-position
	var direct:=p-position
	var desired_yaw:=atan2(aim.z,aim.x)
	var subject_yaw:=atan2(direct.z,direct.x)
	var vertical_half:=deg_to_rad(cam.fov*.5)
	var view_size:=cam.get_viewport().get_visible_rect().size
	var aspect:=view_size.x/maxf(1.0,view_size.y)
	var horizontal_half:=atan(tan(vertical_half)*aspect)
	var aim_yaw_limit:=horizontal_half*.52
	var edge_yaw_limit:=horizontal_half*.75
	if oversized and subject_radius<=1.45:
		# Intermediate wide/tall carcasses need physical edge room during
		# real heading reversal. The 1.20 radius envelope bounds the widest
		# catalog cylinder (sqrt(r²+(width/2)²)); use actual eye distance,
		# not a radius-normalized mount. Keep ordinary and original ultra
		# yaw exactly unchanged. Aim smoothing and bounded correction remain.
		var angular_extent:=asin(clampf(subject_radius*1.20/maxf(.05,direct.length()),0.,.98))
		var safe_yaw_limit:=maxf(deg_to_rad(3.),horizontal_half-angular_extent-deg_to_rad(6.))
		aim_yaw_limit=minf(aim_yaw_limit,safe_yaw_limit*.72)
		edge_yaw_limit=minf(edge_yaw_limit,safe_yaw_limit)
	desired_yaw=subject_yaw+clampf(wrapf(desired_yaw-subject_yaw,-PI,PI),-aim_yaw_limit,aim_yaw_limit)
	handheld_yaw=lerp_angle(handheld_yaw,desired_yaw,1.0-exp(-dt*(7.0 if comfort else 5.2)))
	var edge_error:=wrapf(subject_yaw-handheld_yaw,-PI,PI)
	if absf(edge_error)>edge_yaw_limit:
		# Extra bounded yaw only when the tire is leaving the visible edge;
		# no direct look_at and no abrupt centre-lock.
		var correction:=clampf(edge_error-signf(edge_error)*edge_yaw_limit,-dt*2.7,dt*2.7)
		handheld_yaw+=correction
	var direct_pitch:=atan2(direct.y,Vector2(direct.x,direct.z).length())
	var aim_pitch:=atan2(aim.y,Vector2(aim.x,aim.z).length())
	var max_pitch:=deg_to_rad(15.0 if subject_radius>1.0 else 9.0)
	var min_pitch:=deg_to_rad(-27.0)
	aim_pitch=clampf(aim_pitch,direct_pitch-vertical_half*.62,direct_pitch+vertical_half*.62)
	aim_pitch=clampf(aim_pitch,min_pitch,max_pitch)
	var vertical_window:Dictionary={}
	var actual_vertical_guard:=vertical_review or minimum_fit_enabled(subject_radius)
	if actual_vertical_guard:
		vertical_window=handheld_vertical_window(position,p,subject_radius)
		if vertical_window.possible:aim_pitch=clampf(aim_pitch,float(vertical_window.low),float(vertical_window.high))
	handheld_pitch=clampf(lerpf(handheld_pitch,aim_pitch,1.0-exp(-dt*(6.8 if comfort else 5.0))),min_pitch,max_pitch)
	if actual_vertical_guard and bool(vertical_window.get("possible",false)):
		# An extra bounded edge correction is used only if the real tire
		# leaves its padded optical envelope; otherwise original lag stays.
		var safe_pitch:=clampf(handheld_pitch,float(vertical_window.low),float(vertical_window.high))
		handheld_pitch=move_toward(handheld_pitch,safe_pitch,dt*3.8)
	var target_roll:=clampf(-sway*.035+sin(handheld_age*2.1)*.006,-.015,.015) if not comfort else 0.0
	handheld_roll=lerpf(handheld_roll,target_roll,1.0-exp(-dt*3.5))
	var look:=Vector3(cos(handheld_yaw)*cos(handheld_pitch),sin(handheld_pitch),sin(handheld_yaw)*cos(handheld_pitch))
	focal=position+look*maxf(1.0,aim.length())
	cam.look_at(focal,Vector3.UP)
	if absf(handheld_roll)>.0001:cam.rotate_object_local(Vector3.BACK,handheld_roll)
	var eye_floor:=terrain_y(cam,terrain,provider,position,p)
	var envelope_floor:=handheld_floor(cam,terrain,provider,position,p)
	last={"active":true,"handheld":true,"position":LabTrace.vec(position),"ground_eye_m":position.y-eye_floor,"desired_ground_eye_m":HANDHELD_EYE_M,"horizontal_m":Vector2(position.x-p.x,position.z-p.z).length(),"ground_feed_m":feed,"camera_vertical_delta_m":position.y-old_pos.y,"camera_vertical_speed_mps":motion.y,"tire_vertical_speed_mps":v.y,"sway_m":sway,"strategy":strategy,"safety":safety,"safety_count":safety_count,"emergency_cuts":emergency_cuts,"camera_step_m":position.distance_to(old_pos),"camera_sphere_clear":handheld_clear(cam,terrain,provider,position,p),"ground_envelope_clear":position.y>=envelope_floor-.001,"ground_envelope_margin_m":position.y-envelope_floor,"subject_los":visible(cam,terrain,provider,p,position),"pitch_deg":rad_to_deg(handheld_pitch),"roll_deg":rad_to_deg(handheld_roll),"comfort":comfort,"lookahead_m":Vector2(ahead.x-p.x,ahead.z-p.z).length(),"subject_pitch_deg":rad_to_deg(direct_pitch)}
	if not high_eye_receipt.is_empty():last["high_eye_settle"]=high_eye_receipt
	if ExperimentalFeatures.runtime_requested(SWEPT_BYPASS_FLAG):
		last["swept_bypass_steps"]=handheld_bypass_steps
		last["swept_bypass_side"]=handheld_bypass_side
	if ExperimentalFeatures.runtime_requested(REACHABLE_RETURN_FLAG):
		last["retained_return_active"]=retained_return_active
		last["retained_return_turn_deg"]=retained_return_turn_deg
	if minimum_fit_enabled(subject_radius):last["minimum_clear_fit_m"]=range_m
	if vertical_review:
		last["airborne_vertical_window"]=vertical_window.duplicate()
		last["airborne_fit_range_m"]=range_m
	if oversized:
		last["oversize_fit_range_m"]=range_m
		last["oversize_arc_active"]=oversize_arc_active
		last["oversize_min_range_m"]=minimum_view_range
	refresh_handheld_frame(cam,p)

func refresh_handheld_frame(cam:Camera3D,p:Vector3)->void:
	# Descent calls again after its physical-lens update; telemetry then
	# reflects the actual visible frame rather than the previous FOV.
	if not bool(last.get("handheld",false)):return
	var size:=cam.get_viewport().get_visible_rect().size
	var screen:=cam.unproject_position(p)
	var front:=not cam.is_position_behind(p)
	var uv:=Vector2(screen.x/maxf(1.0,size.x),screen.y/maxf(1.0,size.y))
	last["framed"]=front and cam.is_position_in_frustum(p)
	last["subject_uv"]=[uv.x,uv.y] if uv.is_finite() else []
	last["fov_deg"]=cam.fov
	last["horizon_floor_fraction_estimate"]=clampf(.5-tan(handheld_pitch)/(2.0*maxf(.01,tan(deg_to_rad(cam.fov*.5)))),0.0,1.0)

func snapshot()->Dictionary:return last.duplicate()
