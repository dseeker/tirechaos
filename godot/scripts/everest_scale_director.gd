class_name EverestScaleDirector
extends Camera3D
## Standalone 1m-unit alpine cinematography. The terrain and real rigid body
## remain authoritative; this script never changes physics, time or scoring.
enum View { SUMMIT, CHASE, TUMBLE, VISTA, SNOW_SLAB, FORMATION, IMPACT, SKATE }
const NAMES:=["SUMMIT","DESCENT","AIRBORNE TUMBLE","CLIFF REVEAL","SNOW SLAB RELEASE","FORMATION DRONE","IMPACT ORBIT","SKATE CAM"]
const FAR_METRES:=12000.0
const VISTA_SECONDS:=1.65
const SLAB_SECONDS:=2.25
# Held automatic geographic impact framing only. Not a camera/physics override.
const ImpactFrameReview=preload("res://scripts/impact_framing.gd")
const GeographicPairFrame=preload("res://scripts/geographic_pair_framing.gd")
const IMPACT_REVIEW_MAX_M:=11.6
var impact_frame_review:bool="--everest-impact-framing-review" in OS.get_cmdline_user_args() and not "--no-everest-impact-framing-review" in OS.get_cmdline_user_args()
var impact_frame_review_last:Dictionary={}
var impact_pair_envelope_review:bool=impact_frame_review and "--everest-impact-pair-envelope-review" in OS.get_cmdline_user_args() and not "--no-everest-impact-pair-envelope-review" in OS.get_cmdline_user_args()
var impact_pair_envelope_last:Dictionary={}
var view:=View.SUMMIT
var formation:=preload("res://scripts/formation_drone.gd").new()
var formation_enabled:=false
var manual_view:=0 # 0 auto Skate / 1 formation / 2 human eye / 3 manual Skate
var skate:=SkateCameraRig.new()
var automatic_cinematics:=0
var impact_cinematic:=ImpactCinematic.new()
var radius:=.4
var terrain:Node3D
var optic:=CinematicLens.new()
var physical:CameraAttributesPhysical
var initialized:=false
var reduce_motion:=false
var lens_strength:=1.0
var forward:=Vector3.RIGHT
var relative_position:=Vector3.ZERO
var relative_focus:=Vector3.ZERO
var tracked_position:=Vector3.ZERO
var vista_remaining:=0.0
var vista_cooldown:=0.0
var slab_remaining:=0.0
var slab_cooldown:=0.0
var slab_point:=Vector3.ZERO
var slab_downhill:=Vector3.ZERO
var slab_severity:=0.0
var releases:=0
var last_clearance:=0.0
var last_speed:=0.0
var last_spin:=0.0
var previous_sample:=Vector3.ZERO
var start_position:=Vector3.ZERO
var start_altitude:=0.0
var altitude:=0.0
var lowest_altitude:=0.0
var path_metres:=0.0
var airborne_seconds:=0.0
var longest_airborne:=0.0
var sampled:=false
var camera_near:=.12
# Extreme cliff readability is an explicit safety exception, never a tire
# size normalization. Ordinary fixed ground mounts remain exact.
var visibility_guard_active:=false
var visibility_guard_latched:=false
var visibility_guard_frames:=0
var visibility_guard_before_px:=0.0

func configure(source:Node3D,subject_radius:float,calibrated_attributes:CameraAttributesPhysical=null) -> void:
	terrain=source
	radius=maxf(.12,subject_radius)
	camera_near=clampf(radius*.3,.08,.42)
	near=camera_near
	far=FAR_METRES
	# Copy stage calibration. Never mutate the terrain's lighting resource.
	physical=calibrated_attributes.duplicate() as CameraAttributesPhysical if is_instance_valid(calibrated_attributes) else CameraAttributesPhysical.new()
	if calibrated_attributes==null:
		physical.exposure_aperture=8.0
		physical.exposure_shutter_speed=500.0
		physical.exposure_sensitivity=100.0
	physical.frustum_near=camera_near
	physical.frustum_far=FAR_METRES
	attributes=physical
	optic=CinematicLens.new()
	reset()

func reset() -> void:
	skate.reset();automatic_cinematics=0
	formation.stop()
	impact_cinematic.reset()
	initialized=false
	sampled=false
	view=View.SUMMIT
	vista_remaining=0.0
	vista_cooldown=0.0
	slab_remaining=0.0
	slab_cooldown=0.0
	slab_severity=0.0
	releases=0
	path_metres=0.0
	airborne_seconds=0.0
	longest_airborne=0.0
	last_clearance=0.0
	last_speed=0.0
	last_spin=0.0
	visibility_guard_active=false;visibility_guard_latched=false;visibility_guard_frames=0;visibility_guard_before_px=0.0

static func smooth_planar_heading(previous:Vector3,goal:Vector3,weight:float) -> Vector3:
	var old:=Vector2(previous.x,previous.z)
	var next:=Vector2(goal.x,goal.z)
	if not old.is_finite() or old.length_squared()<.000001:old=Vector2.RIGHT
	if not next.is_finite() or next.length_squared()<.000001:next=old
	var angle:=lerp_angle(atan2(old.y,old.x),atan2(next.y,next.x),clampf(weight,0.0,1.0))
	return Vector3(cos(angle),0.0,sin(angle))

func _height(p:Vector3) -> float:
	return float(terrain.call("height",p.x,p.z))

func _altitude(y:float) -> float:
	return float(terrain.call("altitude_m",y)) if terrain.has_method("altitude_m") else y

func start_measurement(tire:RigidBody3D) -> void:
	start_position=tire.global_position
	previous_sample=start_position
	start_altitude=_altitude(start_position.y)
	altitude=start_altitude
	lowest_altitude=start_altitude
	path_metres=0.0
	airborne_seconds=0.0
	longest_airborne=0.0
	sampled=true

func sample_physics(tire:RigidBody3D,dt:float,running:bool=true) -> void:
	if not is_instance_valid(terrain) or not is_instance_valid(tire):return
	if not sampled:start_measurement(tire)
	var p:=tire.global_position
	if not p.is_finite():return
	altitude=_altitude(p.y)
	last_clearance=maxf(0.0,p.y-_height(p)-radius)
	last_speed=tire.linear_velocity.length()
	last_spin=tire.angular_velocity.length()*60.0/TAU
	if running:
		path_metres+=p.distance_to(previous_sample)
		lowest_altitude=minf(lowest_altitude,altitude)
		if last_clearance>maxf(.35,radius*.25):
			airborne_seconds+=maxf(0.0,dt)
			longest_airborne=maxf(longest_airborne,airborne_seconds)
		else:airborne_seconds=0.0
	previous_sample=p

# Connect only to a successful physical snow-release signal. Never predict
# or initiate an avalanche, and never write Engine.time_scale or tire velocity.
func snow_slab_release(point:Vector3,downhill:Vector3,severity:float) -> void:
	if not point.is_finite() or not downhill.is_finite() or not is_finite(severity) or severity<=0.0:return
	releases+=1
	slab_point=point
	slab_downhill=downhill.normalized()
	slab_severity=severity
	if manual_view==0 and not formation_enabled and not reduce_motion and not impact_cinematic.active and slab_cooldown<=0.0 and slab_remaining<=0.0:
		slab_remaining=SLAB_SECONDS
		slab_cooldown=6.0

func begin_impact(tire:RigidBody3D,body:Node3D,point:Vector3,incoming:Vector3,id:String)->bool:
	_camera_settings()
	if formation_enabled or manual_view!=0 or reduce_motion or incoming.length()<4.5 or automatic_cinematics>=3:return false
	if not impact_cinematic.begin(self,tire.global_position,point,incoming,body,maxf(.55,radius),id):return false
	automatic_cinematics+=1
	slab_remaining=0.0
	vista_remaining=0.0
	return true

func cancel_impact()->void:
	if impact_frame_review:impact_frame_review_last.clear()
	if impact_pair_envelope_review:impact_pair_envelope_last.clear()
	if impact_cinematic.active:impact_cinematic.stop()
	if view==View.IMPACT:
		view=View.SKATE if manual_view in [0,3] else View.CHASE
		if view==View.SKATE:skate.resume(self)

func cycle_camera() -> void:
	# Explicit C selection. The moving subject and snow simulation are
	# never interrupted, and the next view starts at the actual camera pose.
	manual_view=(manual_view+1)%4
	formation_enabled=manual_view==1
	cancel_impact()
	skate.reset()
	formation.stop()
	vista_remaining=0.0
	slab_remaining=0.0
	if not formation_enabled:
		relative_position=global_position-tracked_position
		relative_focus=Vector3.ZERO

func telemetry() -> Dictionary:
	return {
		"altitude_m":altitude,"drop_m":maxf(0.0,start_altitude-altitude),
		"max_drop_m":maxf(0.0,start_altitude-lowest_altitude),"path_m":path_metres,
		"radial_m":Vector2(previous_sample.x-start_position.x,previous_sample.z-start_position.z).length(),
		"clearance_m":last_clearance,"speed_kmh":last_speed*3.6,"spin_rpm":last_spin,
		"airtime_s":airborne_seconds,"longest_airtime_s":longest_airborne,
		"camera":NAMES[view],"skate":skate.snapshot(),"manual_camera":manual_view,"slab_releases":releases,"last_slab_severity":slab_severity,
		"visibility_guard_active":visibility_guard_active,"visibility_guard_frames":visibility_guard_frames,"visibility_guard_before_px":visibility_guard_before_px,
		"near_m":camera_near,"far_m":FAR_METRES,"lens":optic.snapshot(),"formation":formation.snapshot(),"impact_active":impact_cinematic.active,"impact_elapsed_real_s":impact_cinematic.elapsed,"impact_factor":impact_cinematic.time_factor()
	}

func _terrain_safe(p:Vector3,desired:Vector3) -> Vector3:
	var d:=desired
	var margin:=maxf(.8,radius*.48)
	d.y=maxf(d.y,_height(d)+margin)
	# DEM is authoritative even when collision chunks stream; check a
	# segment of the actual terrain instead of relying on loaded bodies.
	var origin:=p+Vector3.UP*maxf(.1,radius*.15)
	for pass_index in 3:
		var lift:=0.0
		for i in range(1,13):
			var t:=float(i)/13.0
			var q:=origin.lerp(d,t)
			lift=maxf(lift,(_height(q)+minf(.35,margin*t)-q.y)/t)
		if lift<=.01:break
		d.y+=lift
	# Loaded collider ray is an extra safeguard, never the sole source.
	var ray:=PhysicsRayQueryParameters3D.create(origin,d,1)
	var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		var direction:Vector3=(d-origin).normalized()
		var candidate:Vector3=hit.position-direction*margin
		candidate.y=maxf(candidate.y,_height(candidate)+margin)
		if candidate.distance_to(p)>radius*1.6:d=candidate
	return d

# An actual camera at the valley floor can be kilometres below a falling
# tire. Use the current physical lens and actual viewport pixel projection
# estimate to keep the real carcass readable, without scaling it. This is
# deliberately inactive for ordinary ground poses and normal short hops.
func _readable_camera_position(p:Vector3,desired:Vector3,dt:float)->Vector3:
	var h:=maxf(1.0,get_viewport().get_visible_rect().size.y)
	var tan_half:=maxf(.05,tan(deg_to_rad(clampf(fov,10.,110.)*.5)))
	var distance:=maxf(.01,p.distance_to(desired))
	visibility_guard_before_px=radius*h/(tan_half*distance)
	var cap:=maxf(radius*4.0,radius*h/(6.0*tan_half))
	var needs:=visibility_guard_before_px<6.0
	if not needs and not visibility_guard_latched:
		visibility_guard_active=false;return desired
	var prior:=relative_position
	var goal:=desired-p
	if needs:
		var direction:=goal.normalized()
		if not direction.is_finite() or direction.length_squared()<.1:direction=Vector3.UP
		goal=direction*(cap*.78)
	var candidate_offset:=goal
	if initialized and prior.is_finite() and prior.length()>.2 and prior.length()<=cap:
		candidate_offset=prior.lerp(goal,1.0-exp(-maxf(dt,0.0)*5.0))
	var side:=forward.cross(Vector3.UP).normalized()
	var alternatives:Array[Vector3]=[candidate_offset,goal,(-forward*.7+side*.8+Vector3.UP*.45).normalized()*cap*.65,(-forward*.7-side*.8+Vector3.UP*.45).normalized()*cap*.65,Vector3.UP*cap*.55]
	var resolved:=desired
	for offset in alternatives:
		var q:=_terrain_safe(p,p+offset.limit_length(cap*.90))
		if p.distance_to(q)>cap or not q.is_finite():continue
		if not get_world_3d().direct_space_state.intersect_shape(skate.sphere_query(self,q),1).is_empty():continue
		resolved=q;break
	visibility_guard_latched=needs or resolved.distance_to(desired)>.25
	visibility_guard_active=visibility_guard_latched
	if visibility_guard_active:visibility_guard_frames+=1
	return resolved if visibility_guard_active else desired

func _impact_review_width(tire:RigidBody3D)->float:
	if tire is TireDeformableBody:return maxf(.05,tire.deformation.width)
	return 0.0

func _impact_review_clear(p:Vector3,target:Vector3,eye:Vector3,min_subject:float,paired:bool)->Dictionary:
	# Test actual final optical eye; the previous real world eye is swept
	# around the current subject, not a Cartesian chord through the tire.
	if not eye.is_finite() or eye.y<_height(eye)+.35 or eye.distance_to(p)<min_subject:
		return {"clear":false,"reason":"ground_or_tire_extent"}
	if not skate.visible(self,terrain,Callable(),p,eye):
		return {"clear":false,"reason":"terrain_los"}
	if paired and not skate.visible(self,terrain,Callable(),target,eye):
		return {"clear":false,"reason":"paired_terrain_los"}
	var space:=get_world_3d().direct_space_state
	var q:=skate.sphere_query(self,eye);q.collision_mask=15
	if not space.intersect_shape(q,8).is_empty():
		return {"clear":false,"reason":"final_sphere_overlap"}
	var arc:=impact_cinematic._handoff_arc_clear(self,terrain,p,global_position,eye,min_subject)
	if not arc.clear:return {"clear":false,"reason":arc.reason}
	return {"clear":true,"reason":"actual_swept_clear","samples":arc.samples}

func _review_impact_eye(p:Vector3,target:Vector3,desired:Vector3,width:float,paired:bool)->Dictionary:
	var radial:=desired-p
	var old_m:=radial.length()
	var subject:=sqrt(radius*radius+width*width*.25)+.20
	var min_m:=maxf(2.7,radius*3.4)
	var distance:=clampf(old_m,min_m,IMPACT_REVIEW_MAX_M)
	if old_m>.001 and absf(distance-old_m)>.055:
		# Same existing director azimuth and optical aim. Only accept a real
		# safe range change, never a camera cut or replacement subject.
		var eye:=impact_cinematic.terrain_safe(self,terrain,p,p+radial.normalized()*distance,radius)
		if eye.distance_to(p)<=12.0 and eye.distance_to(p)>=min_m-.05:
			var tested:=_impact_review_clear(p,target,eye,subject,paired)
			if tested.clear:return {"position":eye,"mm_scale":clampf(eye.distance_to(p)/old_m,.65,1.35),"corrected":true,"clear":true,"reason":tested.reason,"sweep_samples":tested.samples}
			return {"position":desired,"mm_scale":1.0,"corrected":false,"clear":false,"reason":tested.reason}
		return {"position":desired,"mm_scale":1.0,"corrected":false,"clear":false,"reason":"range_vs_terrain"}
	return {"position":desired,"mm_scale":1.0,"corrected":false,"clear":false,"reason":"ordinary_pose_no_new_sweep"}

func _fit_actual_impact_pair(p:Vector3,tire:RigidBody3D,focus:Vector3,width:float)->Vector3:
	var target:=impact_cinematic.tracked as RigidBody3D
	var points:=GeographicPairFrame.target_points(target)
	if not is_instance_valid(target) or points.is_empty():
		impact_pair_envelope_last={"active":true,"full":false,"reason":"unsupported_actual_target_envelope"}
		return focus
	var actual_center:=target.global_position
	var before:=GeographicPairFrame.project(self,p,tire.global_basis,radius,width,points)
	var initial_pose:=global_transform
	var original_mm:=optic.focal_mm
	var chosen:=GeographicPairFrame.at_eye(self,global_position,p,tire.global_basis,radius,width,points,actual_center,focus,original_mm) if not before.full else {}
	var reason:="already_full" if before.full else "unresolved_at_existing_eye"
	var changed:=false
	if not chosen.is_empty():
		GeographicPairFrame.aim(self,chosen.focus)
		optic.fit_focal_cap(float(chosen.mm_cap));fov=optic.fov_degrees()
		var actual:=GeographicPairFrame.project(self,p,tire.global_basis,radius,width,points)
		if actual.full:
			focus=chosen.focus;reason="actual_pair_optical_fit";changed=true
		else:
			# Restore exact old optical pose if real projection differs from
			# candidate prediction. No false claim and no camera translation.
			global_transform=initial_pose;optic.focal_mm=original_mm;optic._apply();fov=optic.fov_degrees()
			reason="actual_pair_fit_rejected"
	var final:=GeographicPairFrame.project(self,p,tire.global_basis,radius,width,points)
	impact_pair_envelope_last={"active":true,"changed":changed,"reason":reason,"before":before,"after":final,"full":final.full,"actual_target_body":str(target.get_meta("target_id","")),"actual_target_points":points.size(),"eye_unchanged":global_position==initial_pose.origin,"focal_before_mm":original_mm,"focal_after_mm":optic.focal_mm}
	return focus

func _aim_subject(p:Vector3)->void:
	var direction:=p-global_position
	if direction.length()>.1:look_at(p,Vector3.UP if absf(direction.normalized().dot(Vector3.UP))<.995 else forward)

func _camera_settings() -> void:
	var settings:=get_node_or_null("/root/PlayerSettings")
	if is_instance_valid(settings):
		var values:Variant=settings.get("values")
		if values is Dictionary:
			reduce_motion=bool(values.get("reduce_motion",false))
			lens_strength=clampf(float(values.get("lens_strength",1.0)),0.0,1.0)

var ground_eye_last:Dictionary={}

func ground_eye_view(source:Node3D,tire:RigidBody3D,dt:float,running:bool)->void:
	skate.reset()
	var p:=tire.global_position
	var pose:=GroundEyeCamera.fixed_pose(self,source,p,forward)
	global_position=pose.position
	if not pose.clear:
		global_position=_terrain_safe(p,global_position)
		pose.strategy="terrain_safety";pose.exception=true
	view=View.CHASE if running else View.SUMMIT
	global_position=_readable_camera_position(p,global_position,dt)
	if visibility_guard_active:pose.strategy="airborne_readability";pose.exception=true
	_aim_subject(p)
	physical.frustum_near=.08;physical.frustum_far=FAR_METRES;near=.08;far=FAR_METRES
	optic.step(dt,physical,GroundEyeCamera.FOCAL_MM,9.0,maxf(.25,-to_local(p).z),true,"EVEREST_CHASE_SCALE" if running else "EVEREST_SUMMIT_SCALE",not initialized or not running)
	fov=optic.fov_degrees()
	relative_position=global_position-p;relative_focus=Vector3.ZERO;tracked_position=p;initialized=true
	ground_eye_last=GroundEyeCamera.telemetry(source,global_position,p,pose)

func ready_ground_view(source:Node3D,tire:RigidBody3D,subject_radius:float,dt:float,aim:Vector3)->void:
	if not is_instance_valid(source) or not is_instance_valid(tire):return
	if source!=terrain or not is_instance_valid(physical):configure(source,subject_radius)
	radius=maxf(.12,subject_radius)
	visibility_guard_active=false;visibility_guard_latched=false
	forward=GroundEyeCamera.planar(aim)
	_camera_settings()
	cancel_impact()
	ground_eye_view(source,tire,clampf(dt,0.0,.12),false)

func track(source:Node3D,tire:RigidBody3D,subject_radius:float,real_dt:float,running:bool=true) -> void:
	if not is_instance_valid(source) or not is_instance_valid(tire):return
	if source!=terrain or not is_instance_valid(physical):configure(source,subject_radius)
	radius=maxf(.12,subject_radius)
	_camera_settings()
	var dt:=clampf(real_dt,0.0,.12)
	visibility_guard_active=false
	var p:=tire.global_position
	var v:=tire.linear_velocity
	if not p.is_finite() or not v.is_finite():return
	if not sampled:start_measurement(tire)
	var speed:=v.length()
	var clearance:=maxf(0.0,p.y-_height(p)-radius)
	if not running or reduce_motion or formation_enabled:cancel_impact()
	impact_cinematic.step_clock(real_dt)
	if not running:
		ground_eye_view(source,tire,dt,false);return
	ground_eye_last={}
	if formation_enabled:
		skate.reset()
		view=View.FORMATION
		formation.step(self,p,v,radius,dt,Callable(terrain,"height"))
		global_position=_readable_camera_position(p,global_position,dt)
		if visibility_guard_active:_aim_subject(p)
		optic.step(dt,physical,28.0,9.0,maxf(.25,-to_local(p).z),true,"EVEREST_FORMATION_DRONE",not initialized)
		fov=optic.fov_degrees()
		relative_position=global_position-p
		relative_focus=Vector3.ZERO
		tracked_position=p
		initialized=true
		return
	formation.stop()
	var horizontal:=Vector3(v.x,0.0,v.z)
	var heading:=forward
	if horizontal.length()>1.2:heading=horizontal.normalized()
	elif not initialized and terrain.has_method("normal_at"):
		var n:Vector3=terrain.call("normal_at",p.x,p.z)
		var downhill:=Vector3(n.x,0.0,n.z)
		if downhill.length()>.01:heading=downhill.normalized()
	# Both headings are planar. Azimuth interpolation avoids Vector3.slerp
	# deriving a numerically unstable rotation axis from near-collinear
	# normalized vectors on a real DEM (or an exactly opposite heading).
	forward=smooth_planar_heading(forward,heading,1.0 if not initialized else 1.0-exp(-dt*3.8))
	var side:=forward.cross(Vector3.UP).normalized()
	if impact_cinematic.active:
		var distance:=maxf(2.5,radius*10.0)+minf(speed*.06,maxf(radius*5.0,3.8))
		var chase:=p+(-forward*.90+side*.34+Vector3.UP*.30).normalized()*distance
		var chase_focus:=p+forward*distance*.13+Vector3.UP*clampf(v.y*.025,-distance*.1,distance*.06)
		var handoff:=GroundEyeCamera.fixed_pose(self,terrain,p,forward,SkateCameraRig.EYE_M,SkateCameraRig.DISTANCE_M)
		chase=handoff.position;chase_focus=p
		var review_width:=_impact_review_width(tire) if impact_frame_review else 0.0
		var review_active:=impact_frame_review and review_width>0.0
		var data:=impact_cinematic.pose(dt,self,terrain,p,radius,chase,chase_focus,GroundEyeCamera.FOCAL_MM,review_active,review_width)
		var review:Dictionary={}
		var eye:Vector3=data.position
		var requested_mm:float=data.mm
		if review_active:
			review=_review_impact_eye(p,data.target,eye,review_width,impact_cinematic.paired)
			eye=review.position;requested_mm=clampf(requested_mm*float(review.mm_scale),24.0,80.0)
		global_position=_readable_camera_position(p,eye,dt)
		var focus:Vector3=p if visibility_guard_active else data.focus
		var aim:=focus-global_position
		if aim.length()>.1:look_at(focus,Vector3.UP if absf(aim.normalized().dot(Vector3.UP))<.995 else forward)
		optic.step(dt,physical,requested_mm,lerpf(9.0,float(data.aperture),lens_strength),maxf(.25,-to_local(p.lerp(data.target,.35 if impact_cinematic.paired else 0.0)).z),data.wide,"EVEREST_MOVING_IMPACT",not initialized)
		fov=optic.fov_degrees()
		if review_active:
			var fitted:=ImpactFrameReview.fit(self,focus,p,tire.global_basis,radius,review_width,optic)
			focus=fitted.focus
			# Preserve the actual tracked target in the same authored view.
			# If needed, a real wide lens cap only; no tire/target transform.
			if impact_cinematic.paired:
				for attempt in 4:
					if is_position_in_frustum(data.target) or optic.focal_mm<=24.01:break
					optic.fit_focal_cap(optic.focal_mm*.92);fov=optic.fov_degrees()
			if impact_pair_envelope_review and impact_cinematic.paired:
				focus=_fit_actual_impact_pair(p,tire,focus,review_width)
			elif impact_pair_envelope_review:impact_pair_envelope_last.clear()
			var envelope:=ImpactFrameReview.projected(self,p,tire.global_basis,radius,review_width)
			var sphere:=skate.sphere_query(self,global_position);sphere.collision_mask=15
			var sphere_clear:=get_world_3d().direct_space_state.intersect_shape(sphere,8).is_empty()
			impact_frame_review_last={"range_corrected":review.corrected,"range_clear":review.clear,"range_reason":review.reason,"actual_eye_matches":global_position.distance_to(eye)<.01,"actual_final_sphere_clear":sphere_clear,"actual_subject_los":skate.visible(self,terrain,Callable(),p,global_position),"actual_full":envelope.full,"actual_pair_framed":not impact_cinematic.paired or is_position_in_frustum(data.target),"distance_m":global_position.distance_to(p),"handoff":impact_cinematic.handoff_safety.duplicate(true)}
		elif not is_position_in_frustum(p):look_at(p,Vector3.UP if absf((p-global_position).normalized().dot(Vector3.UP))<.995 else forward)
		view=View.IMPACT
		relative_position=global_position-p;relative_focus=focus-p;tracked_position=p;initialized=true
		if impact_cinematic.elapsed>=ImpactCinematic.DURATION:cancel_impact()
		return
	# Short, actual-airborne vistas punctuate a close tumble view. A
	# prolonged >100m drop does not trap the camera in a tiny-tire vista.
	vista_remaining=maxf(0.0,vista_remaining-dt)
	vista_cooldown=maxf(0.0,vista_cooldown-dt)
	slab_remaining=maxf(0.0,slab_remaining-dt)
	slab_cooldown=maxf(0.0,slab_cooldown-dt)
	if reduce_motion:
		vista_remaining=0.0
		slab_remaining=0.0
	if manual_view==0 and not reduce_motion and running and clearance>maxf(22.0,radius*10.0) and v.y < -10.0 and speed>20.0 and vista_cooldown<=0.0:
		vista_remaining=VISTA_SECONDS
		vista_cooldown=9.0
	var slab_distance:=p.distance_to(slab_point)
	if slab_remaining>0.0 and slab_distance>maxf(18.0,radius*35.0):slab_remaining=0.0
	if not running:view=View.SUMMIT
	elif slab_remaining>0.0:view=View.SNOW_SLAB
	elif vista_remaining>0.0:view=View.VISTA
	elif manual_view==0 and clearance>maxf(18.0,radius*2.0) and speed>20.0:view=View.TUMBLE
	elif manual_view==2:view=View.CHASE
	else:view=View.SKATE
	if view==View.SKATE:
		if not skate.active and initialized:skate.resume(self)
		skate.step(self,p,v,dt,source,Callable(),reduce_motion,radius)
		global_position=_readable_camera_position(p,global_position,dt)
		if visibility_guard_active:
			# Retain the selected Skate view and its actual continuous position.
			# Airborne exception is explicitly not a near-ground measurement.
			_aim_subject(p)
			skate.position=global_position;skate.motion=Vector3.ZERO;skate.focal=p
			skate.last["position"]=LabTrace.vec(global_position)
			skate.last["ground_eye_m"]=global_position.y-_height(global_position)
			skate.last["horizontal_m"]=Vector2(global_position.x-p.x,global_position.z-p.z).length()
			skate.last["strategy"]="airborne_readability";skate.last["safety"]=true
			skate.last["framed"]=is_position_in_frustum(p)
			skate.last["camera_sphere_clear"]=get_world_3d().direct_space_state.intersect_shape(skate.sphere_query(self,global_position),1).is_empty()
		physical.frustum_near=.08;physical.frustum_far=FAR_METRES;near=.08;far=FAR_METRES
		optic.step(dt,physical,SkateCameraRig.FOCAL_MM,9.0,maxf(.25,-to_local(p).z),true,"EVEREST_SKATE_CAM",not initialized)
		fov=optic.fov_degrees()
		relative_position=global_position-p;relative_focus=skate.focal-p;tracked_position=p;initialized=true
		return
	if skate.active:skate.reset()
	if view==View.CHASE:
		ground_eye_view(source,tire,dt,true);return
	# Creative aerial and snow vistas are intentional exceptions to the
	# fixed human-eye reference; actual geometry and mass remain unchanged.
	# Physical subject scale: no artificial giant visual for a tiny model.
	# Maintain ~3–20% of vertical frame on overview/close compositions.
	var distance:=maxf(2.5,radius*10.0)+minf(speed*.06,maxf(radius*5.0,3.8))
	var offset:=Vector3.ZERO
	var lead:=Vector3.ZERO
	var mm:=28.0
	var aperture:=9.0
	match view:
		View.SUMMIT:
			distance=maxf(3.2,radius*13.0)
			offset=(-forward*.93+side*.37+Vector3.UP*.38).normalized()*distance
			lead=forward*distance*.16+Vector3.DOWN*distance*.05
			mm=24.0
			aperture=11.0
		View.CHASE:
			offset=(-forward*.90+side*.34+Vector3.UP*.30).normalized()*distance
			lead=forward*distance*.13+Vector3.UP*clampf(v.y*.025,-distance*.1,distance*.06)
			mm=28.0
		View.TUMBLE:
			offset=(-forward*.65+side*.84+Vector3.UP*.24).normalized()*distance
			lead=forward*distance*.12+Vector3.UP*clampf(v.y*.025,-distance*.14,distance*.08)
			mm=35.0
		View.VISTA:
			distance=clampf(radius*70.0+speed*.04,maxf(8.0,radius*15.0),maxf(12.0,radius*77.0))
			offset=(-forward*.70+side*.85+Vector3.UP*.70).normalized()*distance
			lead=forward*distance*.16+Vector3.DOWN*distance*.23
			mm=24.0
			aperture=11.0
		View.SNOW_SLAB:
			distance=maxf(distance,slab_distance*1.3+radius*4.0)
			distance=minf(distance,maxf(11.0,radius*60.0))
			var direction:=Vector3(slab_downhill.x,0.0,slab_downhill.z).normalized()
			if direction.length_squared()<.2:direction=forward
			offset=(-direction*.55+direction.cross(Vector3.UP)*.90+Vector3.UP*.55).normalized()*distance
			lead=(slab_point-p)*minf(.30,distance*.27/maxf(.1,slab_distance))+Vector3.UP*radius*.2
			mm=28.0
			aperture=11.0
	var safe:=_terrain_safe(p,p+offset)
	var ease:=1.0-exp(-dt*(4.8 if not reduce_motion else 6.5))
	if not initialized:
		relative_position=safe-p
		relative_focus=lead
	else:
		relative_position=relative_position.lerp(safe-p,ease)
		relative_focus=relative_focus.lerp(lead,ease)
	# Translate by actual current subject movement, smooth only the
	# relative shot offset, preventing high-speed world-space follow lag.
	global_position=_readable_camera_position(p,_terrain_safe(p,p+relative_position),dt)
	relative_position=global_position-p
	var focus:=p if visibility_guard_active else p+relative_focus
	if global_position.distance_to(focus)<.2:focus=p-forward*.2
	var aim:=focus-global_position
	var up:=Vector3.UP if absf(aim.normalized().dot(Vector3.UP))<.995 else forward
	look_at(focus,up)
	var depth:=maxf(.25,-to_local(p).z)
	camera_near=clampf(radius*.3,.08,.42)
	physical.frustum_near=camera_near
	physical.frustum_far=FAR_METRES
	near=camera_near
	far=FAR_METRES
	optic.step(dt,physical,mm,aperture,depth,true,"EVEREST_"+NAMES[view].replace(" ","_"),not initialized)
	fov=optic.fov_degrees()
	if not is_position_in_frustum(p):
		var direct:=p-global_position
		if direct.length()>.1:look_at(p,Vector3.UP if absf(direct.normalized().dot(Vector3.UP))<.995 else forward)
		relative_focus=Vector3.ZERO
	initialized=true
	tracked_position=p
