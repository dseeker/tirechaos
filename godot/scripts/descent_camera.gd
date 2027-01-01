class_name DescentCamera
extends Camera3D
# A rule-based shot director; priorities and hold times prevent frantic cuts.
enum Shot { DIRECTOR, CHASE, GOPRO, DRONE, OVERHEAD, HERO, LAUNCH, FORMATION, SKATE }
const LABELS:=["AUTO DIRECTOR","CHASE","GOPRO","DRONE","OVERHEAD","HERO","LAUNCH","FORMATION DRONE","SKATE CAM"]
var manual:=0
var skate:=SkateCameraRig.new()
var formation:=preload("res://scripts/formation_drone.gd").new()
const CYCLE_ORDER:=[Shot.DIRECTOR,Shot.CHASE,Shot.FORMATION,Shot.GOPRO,Shot.DRONE,Shot.OVERHEAD,Shot.HERO,Shot.LAUNCH,Shot.SKATE]
var subject_radius:=.40
const ImpactFrame=preload("res://scripts/impact_framing.gd")
var impact_framing_last:Dictionary={}
# Actual geometric references for the render-only camera safety check.
var close_pair_render_active:=false
var close_pair_render_required:=false
var close_pair_render_points:Array[Vector3]=[]
var close_pair_render_tire_center:=Vector3.ZERO
var close_pair_render_tire_basis:=Basis.IDENTITY
var close_pair_render_tire_radius:=0.
var close_pair_render_tire_width:=0.
var reachable_legacy_return:=false
var reachable_choice_valid:=false
var reachable_choice_turn:=0.
var reachable_choice_range:=0.
# Shared world-scale presentation for the real-SI career.
var career_scale_framing:=false
var ground_eye_last:Dictionary={}
# READY aim input remains instantaneous; only the camera's azimuth eases.
# Fixed eye, range and lens are unchanged for every true-size tire.
const READY_MAX_ANGULAR_RATE:=TAU # 360 degrees/s
const READY_ANGULAR_ACCEL:=40.0*PI # 7200 degrees/s²
const READY_SIDE_DEBOUNCE:=.055
var ready_orbit_active:=false
var ready_orbit_angle:=0.0
var ready_orbit_speed:=0.0
var ready_target_angle:=0.0
var ready_pending_angle:=0.0
var ready_pending_time:=0.0
var ready_pending:=false
var ready_probe:=SphereShape3D.new()

var shot:=Shot.LAUNCH
var hit_time:=0.0
const SHORT_HERO_RETURN_FLAG:=&"skate_short_hero_return_review"
const SHORT_HERO_RETURN_WINDOW_S:=.78
const SHORT_HERO_RETURN_MIN_WINDOW_S:=.65
var short_hero_previous_remaining_s:=0.
var short_hero_ground_return_active:=false
var shot_age:=0.0
var initialized:=false
var focal:=Vector3.ZERO
var hit_point:=Vector3.ZERO
var post_hit_chase:=0.0
var last_forward:=Vector3.RIGHT
const NEAR_HEADING_CROSS_SQ:=1.0e-12
var water_shot:=false
var water_cooldown:=0.0
var aerial_hold:=0.0
var last_clearance:=0.0
var lens:=CinematicLens.new()
var reduce_motion:=false
var lens_effect_strength:=1.0
var interest_id:=""
var interest_point:=Vector3.ZERO
var interest_score:=0.0
var interest_eta:=0.0
var interest_clock:=0.0
var gopro_anchor:=Vector3.ZERO
var gopro_anchored:=false
var gopro_cooldown:=0.0
var visibility_corrections:=0
var visibility_unresolved:=0
var visibility_last:Dictionary={}

# Final eye repair after smoothing, not just the pre-smoothing destination.
# Camera/intended lens only; visibility details included in actual traces.
func ensure_subject_visible(world:MountainWorld,subject:Vector3,radius:float=-1.0)->bool:
	if not CameraSubjectVisibility.allowed():return false
	var r:=subject_radius if radius<0.0 else radius
	var result:=CameraSubjectVisibility.resolve(self,world,subject,r,global_position)
	global_position=result.position
	visibility_last={"clear":result.clear,"strategy":result.strategy,"queries":result.queries,"terrain_samples":result.samples,"correction_m":result.delta_m}
	if result.corrected:visibility_corrections+=1
	if not result.clear:visibility_unresolved+=1
	return result.corrected

# Predict a nearby approach, not the outcome of the physical collision.
# Targets are scored in relative-motion space; no steering/physics writes.
func predict_interest(p:Vector3,v:Vector3,world:MountainWorld) -> void:
	interest_id=""
	interest_score=0.0
	interest_eta=0.0
	if v.length()<5.0 or not is_instance_valid(world.targets): return
	for target in world.targets.get_children():
		if not target is DescentTarget or target.broken or not target.visible: continue
		var rel:Vector3=target.global_position-p
		if rel.length_squared()>35.0*35.0: continue
		var rv:Vector3=v-target.gait_velocity
		rv.y=0.0
		rel.y=0.0
		var eta:=rel.dot(rv)/maxf(0.001,rv.length_squared())
		if eta<0.24 or eta>1.8: continue
		var miss:float=(rel-rv*eta).length()
		var envelope:=1.8 if target.kind==3 else 1.15
		if miss>envelope: continue
		var score:= (1.0-miss/envelope)*0.55+(1.0-absf(eta-1.0)/1.0)*0.30+minf(v.length()/25.0,1.0)*0.15
		if score>interest_score:
			interest_score=score
			interest_id=target.target_id
			interest_eta=eta
			interest_point=target.global_position+target.gait_velocity*eta

func director_snapshot() -> Dictionary:
	return {"skate":skate.snapshot(),"interest":interest_id,"confidence":interest_score,"eta_s":interest_eta,"anchor":LabTrace.vec(gopro_anchor),"anchored":gopro_anchored,"formation":formation.snapshot(),"camera_visibility":visibility_last,"visibility_corrections":visibility_corrections,"visibility_unresolved":visibility_unresolved,"impact_envelope":impact_framing_last}

func _trackside_anchor(p:Vector3,forward:Vector3,side:Vector3,world:MountainWorld) -> bool:
	var point:=interest_point
	for sign_value in [1.0,-1.0]:
		var candidate:Vector3=point+side*7.0*sign_value-forward*1.6
		candidate.y=world.height(candidate.x,candidate.z)+1.55
		var ray:=PhysicsRayQueryParameters3D.create(candidate,p+Vector3.UP*.35,1)
		var ray2:=PhysicsRayQueryParameters3D.create(candidate,point+Vector3.UP*.5,1)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty() and get_world_3d().direct_space_state.intersect_ray(ray2).is_empty():
			gopro_anchor=candidate
			return true
	return false

func reset_transient() -> void:
	short_hero_ground_return_active=false
	reachable_legacy_return=false;reachable_choice_valid=false
	_reset_ready_orbit()
	skate.reset()
	formation.stop()
	hit_time=0.0
	post_hit_chase=0.0
	water_shot=false
	water_cooldown=0.0
	aerial_hold=0.0
	last_clearance=0.0
	lens.elapsed_real=0.0
	interest_id=""
	interest_score=0.0
	interest_clock=0.0
	gopro_anchored=false
	gopro_cooldown=0.0
	visibility_corrections=0;visibility_unresolved=0;visibility_last.clear();impact_framing_last.clear()
	close_pair_render_active=false;close_pair_render_required=false;close_pair_render_points.clear()

func water_contact(point: Vector3,speed: float,skip: bool) -> void:
	if manual==Shot.FORMATION:return
	# A glancing splash earns an actual side-on follow, not a cut to the
	# far shore. Repeated skips do not reset the director every physics tick.
	if speed<5.5 or water_cooldown>0.0 or (hit_time>0.0 and not water_shot): return
	hit_point=point
	hit_time=0.9 if skip else 1.15
	post_hit_chase=0.8
	water_shot=true
	water_cooldown=2.1

func cycle() -> void:
	short_hero_ground_return_active=false
	_reset_ready_orbit()
	skate.reset()
	gopro_anchored=false
	formation.stop()
	manual=CYCLE_ORDER[(CYCLE_ORDER.find(manual)+1)%CYCLE_ORDER.size()]
	shot_age=99.0

func impact(point: Vector3) -> void:
	if manual==Shot.FORMATION:return
	water_shot=false
	hit_point=point
	hit_time=1.05
	post_hit_chase=1.0

func _reset_ready_orbit()->void:
	ready_orbit_active=false;ready_orbit_speed=0.0;ready_pending=false;ready_pending_time=0.0

func _ready_sphere(p:Vector3,motion:Vector3=Vector3.ZERO)->PhysicsShapeQueryParameters3D:
	ready_probe.radius=.16
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=ready_probe;q.transform=Transform3D(Basis.IDENTITY,p);q.motion=motion;q.collision_mask=15
	q.collide_with_bodies=true;q.collide_with_areas=false
	return q

func _ready_clear(world:MountainWorld,p:Vector3,eye:Vector3)->bool:
	if not GroundEyeCamera.line_clear(self,world,p,eye):return false
	var space:=get_world_3d().direct_space_state
	if not space.intersect_shape(_ready_sphere(eye),1).is_empty():return false
	if eye.distance_to(global_position)<.002:return true
	var cast:=space.cast_motion(_ready_sphere(global_position,eye-global_position))
	return cast.size()>=2 and cast[0]>=.999

func _ready_orbit_pose(world:MountainWorld,p:Vector3,forward:Vector3,dt0:float)->Dictionary:
	var pose:=GroundEyeCamera.ready_pose(self,world,p,forward)
	var desired:Vector3=pose.position
	var raw_target:=atan2(desired.z-p.z,desired.x-p.x)
	if not ready_orbit_active or not initialized:
		ready_orbit_active=true;ready_orbit_angle=raw_target;ready_target_angle=raw_target
		ready_orbit_speed=0.0;ready_pending=false;ready_pending_time=0.0
		return pose
	var dt:=clampf(dt0,.001,.12)
	# A tiny slider reversal near the terrain side-selection boundary
	# should not request two opposite orbits. Debounce only large side
	# changes; ordinary input tracking and the aim preview stay immediate.
	if absf(wrapf(raw_target-ready_target_angle,-PI,PI))>PI*.42:
		if not ready_pending or absf(wrapf(raw_target-ready_pending_angle,-PI,PI))>PI*.20:
			ready_pending=true;ready_pending_time=0.0
		ready_pending_angle=raw_target;ready_pending_time+=dt
		if ready_pending_time>=READY_SIDE_DEBOUNCE:
			ready_target_angle=ready_pending_angle;ready_pending=false;ready_pending_time=0.0
	else:
		ready_target_angle=raw_target;ready_pending=false;ready_pending_time=0.0
	var error:=wrapf(ready_target_angle-ready_orbit_angle,-PI,PI)
	# Reserve one discrete step before the continuous stopping envelope.
	# If aim moves inside the stopping distance, permit a small overshoot;
	# never erase angular velocity to snap onto the new target.
	var dv:=READY_ANGULAR_ACCEL*dt
	var stop_speed:=sqrt(dv*dv+2.0*READY_ANGULAR_ACCEL*absf(error))-dv
	var requested_speed:=signf(error)*minf(READY_MAX_ANGULAR_RATE,stop_speed)
	var speed:=move_toward(ready_orbit_speed,requested_speed,dv)
	var step:=speed*dt
	# Exact final landing only if both this move and the following stop
	# respect the acceleration bound; retain its actual measured speed.
	var landing_speed:=error/dt
	if absf(landing_speed)<=dv and absf(landing_speed-ready_orbit_speed)<=dv:
		step=error;speed=landing_speed
	var next_angle:=ready_orbit_angle+step
	# The camera travels on the exact world-metre circle, not a chord
	# between Cartesian endpoints. Keep ground eye height independent
	# of tire radius and preserve the original settled pose.
	var candidate:=p+Vector3(cos(next_angle)*GroundEyeCamera.DISTANCE_M,0.0,sin(next_angle)*GroundEyeCamera.DISTANCE_M)
	candidate.y=GroundEyeCamera.height(world,candidate)+GroundEyeCamera.EYE_M
	var settled:=not ready_pending and absf(wrapf(raw_target-next_angle,-PI,PI))<.0000001
	if settled:candidate=desired;next_angle=raw_target
	var accepted:=_ready_clear(world,p,candidate)
	if not accepted:
		for lift in [.25,.5,1.0,2.0,4.0]:
			var lifted:=candidate+Vector3.UP*float(lift)
			if _ready_clear(world,p,lifted):candidate=lifted;accepted=true;pose.exception=true;pose.strategy="ready_orbit_lift";break
	if accepted:
		ready_orbit_angle=next_angle;ready_orbit_speed=speed
		pose.position=candidate
		if not pose.exception and not settled:pose.strategy="ready_orbit_ease"
	else:
		# Never teleport through a physical object or ridge. Retain the
		# last actual eye and retry a bounded angular step next frame.
		ready_orbit_angle=atan2(global_position.z-p.z,global_position.x-p.x);ready_orbit_speed=0.0
		pose.position=global_position;pose.exception=true;pose.strategy="ready_orbit_blocked_hold"
		pose.clear=GroundEyeCamera.line_clear(self,world,p,global_position)
	return pose

# Ground headings are planar unit vectors. Keep the existing ordinary
# slerp exactly, but don't ask Godot to normalize a vanishing cross axis.
# Near-parallel nlerp differs only below the microradian threshold; opposite
# near-collinear heading needs a stable yaw rather than an invalid axis.
static func smooth_normal_ground_heading(previous:Vector3,goal:Vector3,weight:float)->Vector3:
	var cross_sq:=previous.cross(goal).length_squared()
	if cross_sq>0.0 and cross_sq<NEAR_HEADING_CROSS_SQ:
		if previous.dot(goal)>=0.0:return previous.lerp(goal,weight).normalized()
		return EverestScaleDirector.smooth_planar_heading(previous,goal,weight)
	return previous.slerp(goal,weight).normalized()

# The existing vertical rig is a critically damped physical spring. Estimate
# its zero-velocity settling error from the actual current terrain-relative
# eye, allowing a little earlier pre-ease only when a high detail pose needs
# it. This is independent of tire type, map coordinates and impact outcome.
func _short_hero_return_window(world:MountainWorld)->float:
	var actual_error:=maxf(0.,global_position.y-world.height(global_position.x,global_position.z)-SkateCameraRig.HANDHELD_EYE_M)
	var spring_rate:=7.0 if reduce_motion else 5.4
	for seconds:float in [SHORT_HERO_RETURN_MIN_WINDOW_S,.68,.71,.74,.77,SHORT_HERO_RETURN_WINDOW_S]:
		var remaining_error:=actual_error*(1.+spring_rate*seconds)*exp(-spring_rate*seconds)
		if remaining_error<=.20:return seconds
	return SHORT_HERO_RETURN_WINDOW_S

func update_camera(delta: float, p: Vector3,v: Vector3, running: bool, world: MountainWorld) -> void:
	close_pair_render_active=false;close_pair_render_required=false;close_pair_render_points.clear()
	var real_dt:=minf(delta,0.12)
	if running:_reset_ready_orbit()
	if short_hero_ground_return_active and (manual!=0 or not running):short_hero_ground_return_active=false;skate.reset()
	if manual==Shot.FORMATION:
		skate.reset()
		shot=Shot.FORMATION
		hit_time=0.0
		water_shot=false
		formation.step(self,p,v,subject_radius,real_dt,world.height)
		focal=p
		if ensure_subject_visible(world,p):
			var direction:=p-global_position
			if direction.length()>.1:look_at(p,Vector3.UP if absf(direction.normalized().dot(Vector3.UP))<.995 else Vector3.FORWARD)
			formation.last_offset=global_position-p;formation.measured_distance=formation.last_offset.length()
			formation.elevation_deg=rad_to_deg(atan2(formation.last_offset.y,Vector2(formation.last_offset.x,formation.last_offset.z).length()))
			formation.in_front=formation.last_offset.dot(Vector3(cos(formation.yaw),0,sin(formation.yaw)))
		apply_cinematic_lens(real_dt,world,28.0,9.0,p,true,"FORMATION_DRONE",not initialized)
		initialized=true
		return
	formation.stop()
	hit_time=maxf(0.0,hit_time-real_dt)
	if short_hero_ground_return_active and hit_time>short_hero_previous_remaining_s+.12:
		short_hero_ground_return_active=false;skate.reset()
	water_cooldown=maxf(0.0,water_cooldown-real_dt)
	if hit_time<=0.0:
		post_hit_chase=maxf(0.0,post_hit_chase-real_dt)
		water_shot=false
	var clearance:=maxf(0.0,p.y-world.height(p.x,p.z))
	last_clearance=clearance
	var fast_drop:=running and world.biome>=4 and clearance>2.8 and (v.length()>13.0 or v.y < -7.0)
	if fast_drop: aerial_hold=1.35
	else: aerial_hold=maxf(0.0,aerial_hold-real_dt)
	shot_age+=real_dt
	var horizontal:=Vector3(v.x,0,v.z)
	if horizontal.length()>1.0:
		var goal:=horizontal.normalized()
		if not initialized: last_forward=goal
		else:
			var steer:=1.0-exp(-real_dt*6.2)
			last_forward=smooth_normal_ground_heading(last_forward,goal,steer)
	var forward:=last_forward
	var side:=forward.cross(Vector3.UP)
	gopro_cooldown=maxf(0.0,gopro_cooldown-real_dt)
	interest_clock-=real_dt
	if running and manual==0 and interest_clock<=0.0:
		predict_interest(p,v,world)
		interest_clock=.13
	elif not running:
		interest_id=""
		interest_score=0.0
	var desired:=Shot.LAUNCH
	if manual!=0: desired=Shot.LAUNCH if not running and manual==Shot.SKATE else manual as Shot
	elif running:
		if hit_time>0.0: desired=Shot.HERO
		elif post_hit_chase>0.0: desired=Shot.SKATE if career_scale_framing else Shot.CHASE
		elif (aerial_hold>0.0 or (clearance>2.0 and v.length()>10.0)) and (not career_scale_framing or clearance>18.0): desired=Shot.DRONE
		elif not reduce_motion and shot==Shot.GOPRO and gopro_anchored and shot_age<1.65 and p.distance_to(gopro_anchor)<19.0:
			desired=Shot.GOPRO
		elif not reduce_motion and shot==Shot.CHASE and shot_age>2.7 and v.length()>7.0 and interest_score>.65 and interest_eta>.75 and clearance<1.8 and gopro_cooldown<=0.0:
			if _trackside_anchor(p,forward,side,world):
				gopro_anchored=true
				desired=Shot.GOPRO
		else: desired=Shot.SKATE if career_scale_framing else Shot.CHASE
	if desired!=shot and (shot_age>1.3 or desired==Shot.HERO or (desired==Shot.DRONE and fast_drop) or (shot==Shot.HERO and hit_time<=0.0) or not running or (running and desired==Shot.SKATE and shot==Shot.LAUNCH)):
		if shot==Shot.GOPRO:
			gopro_cooldown=5.0
			gopro_anchored=false
		if desired==Shot.SKATE and initialized:
			if SkateCameraRig.ready_enabled() and shot==Shot.LAUNCH and skate.ready_primed:
				# Retain the same operator spring/heading/pitch across release.
				skate.ready_primed=false
			elif short_hero_ground_return_active and skate.active:
				# The same actual damped operator has already been easing in
				# during the last part of the automatic detail shot.
				short_hero_ground_return_active=false
			else:skate.resume(self)
		shot=desired
		shot_age=0.0
	if shot==Shot.SKATE and running:
		ground_eye_last={}
		hit_time=0.0;water_shot=false
		skate.step(self,p,v,real_dt,world,Callable(),reduce_motion,subject_radius)
		focal=skate.focal
		near=.08
		apply_cinematic_lens(real_dt,world,SkateCameraRig.FOCAL_MM,9.0,p,true,"SKATE_CAM",not initialized)
		# The handheld rig owns pitch and horizon; the legacy direct-to-hub
		# re-aim would defeat its ground composition after the lens update.
		if SkateCameraRig.handheld_enabled():skate.refresh_handheld_frame(self,p)
		else:ensure_framed(p)
		initialized=true
		return
	if not running and career_scale_framing and shot==Shot.LAUNCH and manual in [Shot.DIRECTOR,Shot.SKATE] and SkateCameraRig.ready_enabled():
		# READY has the final grounded operator and same wide glass from the
		# first view. On a manual camera return, do not snap the eye.
		near=.08
		if not initialized:apply_cinematic_lens(0.,world,SkateCameraRig.FOCAL_MM,9.0,p,true,"SKATE_READY",true)
		skate.step_ready_handheld(self,p,forward,real_dt,world,Callable(),reduce_motion,subject_radius,not initialized)
		focal=skate.focal
		apply_cinematic_lens(real_dt,world,SkateCameraRig.FOCAL_MM,9.0,p,true,"SKATE_READY",not initialized)
		skate.refresh_handheld_frame(self,p)
		var pose:Dictionary={"position":global_position,"strategy":skate.last.get("strategy","ready_handheld"),"exception":skate.last.get("safety",false),"clear":skate.last.get("subject_los",false)}
		ground_eye_last=GroundEyeCamera.telemetry(world,global_position,p,pose)
		for key in ["ready_primed","ready_actual_azimuth_deg","ready_target_azimuth_deg","ready_angular_speed_deg_s","ready_ordinary_nominal_standoff_m"]:
			ground_eye_last[key]=skate.last.get(key)
		ground_eye_last["ready_target_pending"]=false
		initialized=true
		return
	if running and career_scale_framing and manual==0 and shot==Shot.HERO and hit_time>0. and SkateCameraRig.handheld_enabled() and ExperimentalFeatures.runtime_requested(SHORT_HERO_RETURN_FLAG) and (short_hero_ground_return_active or hit_time<=_short_hero_return_window(world)):
		# Keep the real original short HERO shot, hit_time countdown,
		# water/impact timing, and early detail view. Only its final part
		# eases through the existing physical handheld springs; never cut
		# or snap a high spectator pose into the default running operator.
		if not short_hero_ground_return_active:
			skate.resume(self)
			short_hero_ground_return_active=true
		short_hero_previous_remaining_s=hit_time
		ground_eye_last={}
		skate.step(self,p,v,real_dt,world,Callable(),reduce_motion,subject_radius)
		focal=skate.focal;near=.08
		apply_cinematic_lens(real_dt,world,SkateCameraRig.FOCAL_MM,9.0,p,true,"SKATE_HERO_RETURN",false)
		skate.refresh_handheld_frame(self,p)
		initialized=true
		return
	if short_hero_ground_return_active:short_hero_ground_return_active=false
	if skate.active:skate.reset()
	# Human-eye scale is the default READY and ordinary CHASE only. Full
	# panoramic, orbit and impact compositions retain authored freedom.
	if career_scale_framing and shot in [Shot.LAUNCH,Shot.CHASE]:
		var pose:=_ready_orbit_pose(world,p,forward,real_dt) if not running else GroundEyeCamera.fixed_pose(self,world,p,forward)
		global_position=pose.position
		var corrected:=ensure_subject_visible(world,p)
		if corrected:pose.strategy="line_of_sight_safety";pose.exception=true
		focal=p
		look_at(p,Vector3.UP)
		apply_cinematic_lens(real_dt,world,GroundEyeCamera.FOCAL_MM,9.0,p,true,"LAUNCH_SCALE" if not running else "CHASE_SCALE",not initialized or not running)
		ground_eye_last=GroundEyeCamera.telemetry(world,global_position,p,pose)
		if not running:
			ground_eye_last["ready_actual_azimuth_deg"]=rad_to_deg(ready_orbit_angle)
			ground_eye_last["ready_target_azimuth_deg"]=rad_to_deg(ready_target_angle)
			ground_eye_last["ready_angular_speed_deg_s"]=rad_to_deg(ready_orbit_speed)
			ground_eye_last["ready_target_pending"]=ready_pending
		initialized=true
		return
	ground_eye_last={}
	var focus:=p+forward*1.1
	var offset: Vector3
	var focal_mm:=28.0
	var aperture:=9.0
	var deep_focus:=true
	var lens_profile:="DIRECTOR_WIDE"
	var focus_subject:=p
	match shot:
		Shot.LAUNCH:
			focus=p+forward*1.9
			offset=-forward*8.4+Vector3.UP*3.9+side*2.4
			focal_mm=24.0
			aperture=9.0
			lens_profile="LAUNCH_WIDE"
		Shot.CHASE:
			var lookahead:=clampf(1.15+v.length()*.083,1.5,3.8)
			focus=p+forward*lookahead+Vector3.UP*clampf(v.y*.03,-.75,.65)
			# Preserve a layered landscape and off-center tire with breathing
			# room toward a possible contact, rather than a vertical chase rail.
			if manual==0 and interest_score>.35:
				focus=focus.lerp(interest_point+Vector3.UP*.3,interest_score*.26)
			focus+=side*.55
			offset=-forward*(4.8+minf(4.0,v.length()*.13))+Vector3.UP*(2.25+minf(.65,v.length()*.028))+side*2.15
			focal_mm=clampf(29.0-v.length()*.20,24.0,29.0)
			aperture=9.0
			lens_profile="CHASE_WIDE"
		Shot.GOPRO:
			if not gopro_anchored or (manual!=0 and p.distance_to(gopro_anchor)>22.0):
				gopro_anchor=p+side*6.0+forward*3.0
				gopro_anchor.y=world.height(gopro_anchor.x,gopro_anchor.z)+1.55
				gopro_anchored=true
			focus=p+forward*.65
			offset=gopro_anchor-focus
			focal_mm=24.0
			aperture=11.0
			lens_profile="GOPRO_WIDE"
		Shot.DRONE:
			if world.biome==5 and running:
				# A broad three-quarter cliff reveal shows the drop below the
				# airborne tire; the near foreground remains identifiable.
				var reveal:=clampf(clearance*.28+v.length()*.16,3.0,8.0)
				focus=p+forward*(3.1+reveal*.45)+Vector3.DOWN*minf(4.5,clearance*.26)
				offset=-forward*(6.3+reveal*.52)+Vector3.UP*(6.8+reveal*.55)+side*(7.8+reveal*.64)
				focal_mm=28.0+minf(4.0,reveal*.5)
			else:
				focus=p+forward*4.1
				offset=-forward*8.0+Vector3.UP*10.5+side*7.5
				focal_mm=28.0
			aperture=11.0
			lens_profile="DRONE_WIDE"
		Shot.OVERHEAD:
			focus=p+forward*1.6
			offset=-forward*3.5+Vector3.UP*25.0+side*0.1
			focal_mm=35.0
			aperture=11.0
			lens_profile="OVERHEAD_WIDE"
		Shot.HERO:
			if water_shot and hit_time>0.0:
				var spread:=clampf(v.length()*.17,1.0,3.2)
				focus=p.lerp(hit_point,minf(.42,2.1/maxf(2.1,p.distance_to(hit_point))))
				offset=-forward*(3.25+spread*.64)+Vector3.UP*(1.65+spread*.36)+side*(4.8+spread*.90)
				focal_mm=52.0
				aperture=2.8
				deep_focus=false
				lens_profile="WATER_DETAIL"
				focus_subject=p.lerp(hit_point,.26 if p.distance_to(hit_point)<3.0 else .10)
			else:
				var separation:=p.distance_to(hit_point) if hit_time>0.0 else 0.0
				focus=p.lerp(hit_point,minf(.32,1.5/maxf(1.5,separation))) if hit_time>0.0 else p
				offset=forward*(3.3+minf(1.5,separation*.14))+Vector3.UP*1.8+side*(4.5+minf(2.5,separation*.2))
				focal_mm=lerpf(65.0,50.0,smoothstep(2.4,8.0,separation))
				aperture=2.4
				deep_focus=false
				lens_profile="IMPACT_DETAIL"
				focus_subject=p.lerp(hit_point,.25 if separation<3.0 else 0.0) if hit_time>0.0 else p
		_:
			offset=-forward*5.0+Vector3.UP*3.0
	if shot==Shot.HERO and hit_time>0.0 and not reduce_motion:
		offset+=side*sin(hit_time*41.0)*0.07*hit_time+Vector3.UP*sin(hit_time*33.0)*0.045*hit_time
	# Do not normalize the 0.415–4.029 m catalog to similar screen size.
	var scale_factor:=clampf(sqrt(subject_radius/.4),.52,2.4)
	var fixed_scale_launch:=career_scale_framing and shot==Shot.LAUNCH and not running
	var ray_from:=p+Vector3.UP*.35
	if career_scale_framing and shot==Shot.CHASE:
		# Modest clearance growth instead of a proportional zoom-out.
		scale_factor=maxf(.5+.5*scale_factor,subject_radius/1.53)
	if fixed_scale_launch:
		var ground:=Vector3(p.x,world.height(p.x,p.z),p.z)
		# Same ground-relative eye, aim, FOV and terrain avoidance for
		# all fifteen physical tire classes, including the 4m giant.
		focus=ground+forward*1.35+Vector3.UP*1.35
		offset=-forward*8.4+Vector3.UP*3.1+side*2.7
		ray_from=ground+Vector3.UP*1.35
		focus_subject=focus
		lens_profile="LAUNCH_SCALE"
	else:
		if shot in [Shot.LAUNCH,Shot.CHASE,Shot.HERO]:
			focus=p+(focus-p)*scale_factor
		offset*=scale_factor
	var dest:=focus+offset
	dest.y=maxf(dest.y,world.height(dest.x,dest.z)+0.85)
	var ray:=PhysicsRayQueryParameters3D.create(ray_from,dest,1)
	var obstruction:=get_world_3d().direct_space_state.intersect_ray(ray)
	if not obstruction.is_empty():
		# A stationary action camera must never travel through terrain;
		# abandon a blocked auto angle instead of dragging it along the hill.
		if shot==Shot.GOPRO and manual==0:
			shot=Shot.CHASE
			gopro_anchored=false
			gopro_cooldown=5.0
			shot_age=0.0
			offset=-forward*6.5+Vector3.UP*3.0+side*2.1
			dest=p+offset
			focus=p+forward*1.8
			focal_mm=28.0
			aperture=9.0
			lens_profile="CHASE_WIDE"
		else:
			dest=obstruction.position+Vector3.UP*0.7
			if shot==Shot.GOPRO: gopro_anchor=dest
		dest.y=maxf(dest.y,world.height(dest.x,dest.z)+0.8)
	var follow_gain:=12.0 if shot==Shot.HERO and hit_time>0.0 else 6.0+clampf(v.length()*.21,0.0,6.0)
	var smooth:=1.0-exp(-real_dt*follow_gain)
	var reset_lens:=not initialized
	if not initialized or position.distance_to(p)>65.0:
		focal=focus
		position=dest
		initialized=true
	else:
		focal=focal.lerp(focus,smooth)
		# Cut onto a fixed practical camera once; the mount never follows
		# the tire afterwards (only pans). A new manual mode resets it.
		position=dest if shot==Shot.GOPRO and gopro_anchored else position.lerp(dest,smooth)
	position.y=maxf(position.y,world.height(position.x,position.z)+0.65)
	ensure_subject_visible(world,p)
	if position.distance_to(focal)>0.1:
		look_at(focal,Vector3.UP)
	apply_cinematic_lens(real_dt,world,focal_mm,aperture,focus_subject,deep_focus,lens_profile,reset_lens)
	# If rapid deflection outruns the eased lens, bias the look-at toward
	# the player tire immediately. No invisible target teleport or path rail.
	if running and manual==0:
		ensure_framed(p)

# Measure the real lower view rays of a prospective grounded return,
# not the current orbit camera. This avoids seating the DEFAULT operator
# where a raised ramp shoulder fills the entire lower view.
func _grounded_return_ray_count(world:MountainWorld,eye:Vector3,focus:Vector3,p:Vector3=Vector3.INF)->int:
	var delta:=focus-eye
	var yaw:=atan2(delta.z,delta.x)
	var pitch:=clampf(atan2(delta.y,Vector2(delta.x,delta.z).length()),deg_to_rad(-27.),deg_to_rad(15. if subject_radius>1. else 9.))
	if p.is_finite() and ExperimentalFeatures.runtime_requested(SkateCameraRig.AIRBORNE_FRAME_FLAG):
		var window:=skate.handheld_vertical_window(eye,p,subject_radius)
		if window.possible:pitch=clampf(pitch,float(window.low),float(window.high))
	var direction:=Vector3(cos(yaw)*cos(pitch),sin(pitch),sin(yaw)*cos(pitch))
	var right:=direction.cross(Vector3.UP).normalized()
	var up:=right.cross(direction).normalized()
	var size:=get_viewport().get_visible_rect().size
	var half:=tan(deg_to_rad(SkateCameraRig.VERTICAL_FOV)*.5)
	var aspect:=size.x/maxf(1.,size.y)
	var space:=get_world_3d().direct_space_state
	var hits:=0
	for x:float in [.28,.5,.72]:
		for y:float in [.70,.87]:
			var ray_dir:Vector3=(direction+right*((x*2.-1.)*half*aspect)+up*((1.-y*2.)*half)).normalized()
			var ray:=PhysicsRayQueryParameters3D.create(eye,eye+ray_dir*80.,1)
			ray.hit_back_faces=true
			var result:=space.intersect_ray(ray)
			if not result.is_empty() and (FreeExplorePlacement.is_ground(world,result.get("collider")) or absf(float(result.position.y)-CameraSubjectVisibility.surface(world,result.position))<.38):hits+=1
	return hits

# Preflight the very same real cinematic polar path and terrain-safe
# placement, plus the *running* .22m sphere/floor along every subarc.
# A low destination that needs the old cinematic lift is not a reachable
# low return, however attractive its projected target might be.
func _grounded_return_arc_reachable(sequence:ImpactCinematic,world:MountainWorld,p:Vector3,focus:Vector3,place:Vector3,width:float)->bool:
	var corrected_focus:=skate.handheld_vertical_focus(place,p,focus,subject_radius)
	var safe:=sequence.terrain_safe(self,world,corrected_focus,place,subject_radius,SkateCameraRig.HANDHELD_EYE_M)
	if safe.distance_to(place)>.04:return false
	var minimum:=sqrt(subject_radius*subject_radius+width*width*.25)+.20
	var polar:=sequence._handoff_arc_clear(self,world,p,global_position,place,minimum)
	if not bool(polar.clear):return false
	var a:=global_position-p;var b:=place-p
	var angle:=absf(Vector2(a.x,a.z).angle_to(Vector2(b.x,b.z)))
	var count:=clampi(ceili(maxf(angle/deg_to_rad(12.),global_position.distance_to(place)/.65)),1,20)
	var previous:=global_position
	for i in range(1,count+1):
		var step:=ImpactCinematic._polar_between(global_position,place,p,float(i)/float(count))
		var tested:=skate.handheld_path(self,world,Callable(),p,previous,step)
		if not bool(tested.clear) or bool(tested.limited) or Vector3(tested.position).distance_to(step)>.001:return false
		previous=step
	return true

func _readable_grounded_return(world:MountainWorld,p:Vector3,heading:Vector3,focus:Vector3,preferred:Vector3,range_m:float,sequence:ImpactCinematic=null,tire_width:float=.25)->Dictionary:
	var preferred_clear:=skate.handheld_clear(self,world,Callable(),preferred,p) and skate.visible(self,world,Callable(),p,preferred)
	var vertical_review:=subject_radius<=SkateCameraRig.HANDHELD_OVERSIZE_RADIUS_M and ExperimentalFeatures.runtime_requested(SkateCameraRig.AIRBORNE_FRAME_FLAG)
	var reach_review:=vertical_review and is_instance_valid(sequence) and ExperimentalFeatures.runtime_requested(SkateCameraRig.REACHABLE_RETURN_FLAG)
	var preferred_fit:=not vertical_review or bool(skate.handheld_vertical_window(preferred,p,subject_radius).possible)
	var preferred_hits:=_grounded_return_ray_count(world,preferred,focus,p) if preferred_clear else 0
	# Maintain the same reachable side through late orbit frames as the
	# tire advances, rather than alternating across an obstacle.
	if reach_review and reachable_choice_valid:
		var prior:=skate.handheld_mount(self,world,Callable(),p,heading,reachable_choice_turn,0.,reachable_choice_range)
		if skate.handheld_clear(self,world,Callable(),prior,p) and skate.visible(self,world,Callable(),p,prior) and bool(skate.handheld_vertical_window(prior,p,subject_radius).possible):
			var ground:=_grounded_return_ray_count(world,prior,focus,p)
			if ground>0 and _grounded_return_arc_reachable(sequence,world,p,focus,prior,tire_width):return {"position":prior,"ground_rays":ground,"alternate":true,"reachable":true}
		reachable_choice_valid=false
	if preferred_hits>0 and preferred_fit and (not reach_review or _grounded_return_arc_reachable(sequence,world,p,focus,preferred,tire_width)):return {"position":preferred,"ground_rays":preferred_hits,"alternate":false,"reachable":reach_review}
	var best:=preferred;var best_hits:=0;var best_cost:=INF;var best_turn:=0.;var best_range:=range_m
	# All alternatives use the identical actual crouched eye/range. No
	# auto-normalizing tire scale, vertical camera rig or scripted route.
	var extras:Array=[0.,.40,.80,1.20,1.60,2.0,2.4,2.8,3.2,4.,5.,6.] if vertical_review else [0.]
	var turns:Array=[0.,-25.,25.,-50.,50.,-85.,85.,-115.,115.,-145.,145.,180.] if vertical_review else [-25.,25.,-50.,50.,-85.,85.,-115.,115.,-145.,145.,180.]
	for extra:float in extras:
		for turn:float in turns:
			var place:=skate.handheld_mount(self,world,Callable(),p,heading,turn,0.,range_m+extra)
			if not skate.handheld_clear(self,world,Callable(),place,p) or not skate.visible(self,world,Callable(),p,place):continue
			if vertical_review and not bool(skate.handheld_vertical_window(place,p,subject_radius).possible):continue
			var ground:=_grounded_return_ray_count(world,place,focus,p)
			if ground<=0:continue
			var cost:=place.distance_to(preferred)+absf(turn)*.006+float(6-ground)*.08
			if cost>=best_cost:continue
			if reach_review and not _grounded_return_arc_reachable(sequence,world,p,focus,place,tire_width):continue
			best_cost=cost;best=place;best_hits=ground;best_turn=turn;best_range=range_m+extra
		# Use the nearest physical range that actually admits the real
		# vertical envelope and visible ground; no aesthetic size scaling.
		if is_finite(best_cost):break
	if reach_review and is_finite(best_cost):
		reachable_choice_valid=true;reachable_choice_turn=best_turn;reachable_choice_range=best_range
	return {"position":best,"ground_rays":best_hits,"alternate":is_finite(best_cost),"reachable":reach_review and is_finite(best_cost)}

func update_impact_cinematic(sequence:ImpactCinematic,dt:float,p:Vector3,v:Vector3,world:MountainWorld,tire_basis:Basis=Basis.IDENTITY,tire_width:float=.25,render_elapsed:float=-1.0)->void:
	short_hero_ground_return_active=false
	var real_dt:=minf(dt,.12)
	var horizontal:=Vector3(v.x,0,v.z)
	if horizontal.length()>1.0:
		last_forward=EverestScaleDirector.smooth_planar_heading(last_forward,horizontal,1.0-exp(-real_dt*6.2))
	var forward:=last_forward
	var side:=forward.cross(Vector3.UP)
	var scale_factor:=clampf(sqrt(subject_radius/.4),.52,2.4)
	var chase_focus:=p+(forward*clampf(1.15+v.length()*.083,1.5,3.8)+Vector3.UP*clampf(v.y*.03,-.75,.65)+side*.55)*scale_factor
	var chase:=chase_focus+(-forward*(4.8+minf(4.0,v.length()*.13))+Vector3.UP*(2.25+minf(.65,v.length()*.028))+side*2.15)*scale_factor
	var chase_mm:=GroundEyeCamera.FOCAL_MM if career_scale_framing else clampf(29.0-v.length()*.20,24.0,29.0)
	var all_auto_return:=career_scale_framing and manual==0 and not sequence.first_career_contact and SkateCameraRig.handheld_enabled() and ExperimentalFeatures.runtime_requested(&"skate_all_impact_return_review")
	var return_measurement:Dictionary={}
	if not all_auto_return:reachable_legacy_return=false;reachable_choice_valid=false
	if career_scale_framing:
		if (sequence.close_pair_review_active or all_auto_return) and manual==0:
			# Actual same crouched operator mount and ground-biased lookahead,
			# with bounded real-speed anticipation. No per-size eye scaling.
			var range_m:=SkateCameraRig.ordinary_range()
			if subject_radius>SkateCameraRig.HANDHELD_OVERSIZE_RADIUS_M:range_m=maxf(SkateCameraRig.HANDHELD_DISTANCE_M,subject_radius*SkateCameraRig.HANDHELD_OVERSIZE_FIT)
			var mount:=skate.handheld_mount(self,world,Callable(),p,forward,0.,0.,range_m)
			chase=mount+forward*minf(horizontal.length()*.23,3.8)
			chase.y=maxf(world.height(chase.x,chase.z)+SkateCameraRig.HANDHELD_EYE_M,skate.handheld_floor(self,world,Callable(),chase,p))
			if Vector2(chase.x-p.x,chase.z-p.z).length()<maxf(1.7,subject_radius+.46) or not skate.handheld_clear(self,world,Callable(),chase,p) or not skate.visible(self,world,Callable(),p,chase):
				chase=mount
			if not skate.handheld_clear(self,world,Callable(),chase,p) or not skate.visible(self,world,Callable(),p,chase):
				var found:=skate.handheld_find(self,world,Callable(),p,forward,chase,range_m)
				if found.clear:chase=found.position
			var ahead:=p+forward*clampf(horizontal.length()*.10,.45,2.1)
			var ground_focus:=world.height(ahead.x,ahead.z)+minf(.65,subject_radius*.6+.22)
			chase_focus=Vector3(ahead.x,lerpf(ground_focus,p.y,.74),ahead.z)
			chase_mm=SkateCameraRig.FOCAL_MM
			if all_auto_return and (render_elapsed if render_elapsed>=0. else sequence.phase_elapsed())>=2.65:
				return_measurement=_readable_grounded_return(world,p,forward,chase_focus,chase,range_m,sequence,tire_width)
				reachable_legacy_return=bool(return_measurement.get("reachable",false))
				chase=return_measurement.position
				if ExperimentalFeatures.runtime_requested(SkateCameraRig.AIRBORNE_FRAME_FLAG) and subject_radius<=SkateCameraRig.HANDHELD_OVERSIZE_RADIUS_M:
					chase_focus=skate.handheld_vertical_focus(chase,p,chase_focus,subject_radius)
		else:
			var handoff:=GroundEyeCamera.fixed_pose(self,world,p,forward,SkateCameraRig.EYE_M,SkateCameraRig.DISTANCE_M) if manual==0 else GroundEyeCamera.fixed_pose(self,world,p,forward)
			chase=handoff.position;chase_focus=p
	var data:=sequence.pose(dt,self,world,p,subject_radius,chase,chase_focus,chase_mm,career_scale_framing and manual==0,tire_width,render_elapsed)
	global_position=data.position
	ensure_subject_visible(world,p)
	focal=data.focus
	var aim:=focal-global_position
	if aim.length()>.1:look_at(focal,Vector3.UP if absf(aim.normalized().dot(Vector3.UP))<.995 else forward)
	shot=Shot.HERO
	initialized=true
	var profile:="IMPACT_TIRE_HANDOFF" if (sequence.close_pair_review_active and not sequence.paired) or (all_auto_return and bool(data.wide)) else "IMPACT_MOVING_ORBIT"
	apply_cinematic_lens(real_dt,world,data.mm,data.aperture,p.lerp(data.target,.35 if sequence.paired else 0.0),data.wide,profile)
	if career_scale_framing:
		if sequence.close_pair_review_active and sequence.paired:
			impact_framing_last=ImpactFrame.fit_pair(self,focal,p,tire_basis,subject_radius,tire_width,sequence.close_pair_target_points,lens)
			focal=impact_framing_last.focus
			sequence.close_pair_frame=impact_framing_last.duplicate()
			sequence.close_pair_frame.erase("focus")
			if not bool(impact_framing_last.whole_pair_clear):
				# A target that cannot be contained by the actual close lens
				# releases the pair immediately; do not render a false pair.
				sequence.release_close_pair(self,p,"actual_projected_pair_limit")
				lens.profile="IMPACT_TIRE_HANDOFF"
				impact_framing_last=ImpactFrame.fit(self,focal,p,tire_basis,subject_radius,tire_width,lens)
				focal=impact_framing_last.focus
				sequence.close_pair_start_focus=focal-p
		else:
			impact_framing_last=ImpactFrame.fit(self,focal,p,tire_basis,subject_radius,tire_width,lens)
			focal=impact_framing_last.focus
		impact_framing_last.erase("focus")
		if all_auto_return and not return_measurement.is_empty():
			impact_framing_last["grounded_return_candidate_rays"]=return_measurement.ground_rays
			impact_framing_last["grounded_return_alternate"]=return_measurement.alternate
			impact_framing_last["grounded_return_candidate"]=LabTrace.vec(return_measurement.position)
			if ExperimentalFeatures.runtime_requested(SkateCameraRig.REACHABLE_RETURN_FLAG):impact_framing_last["grounded_return_reachable"]=return_measurement.get("reachable",false)
		if sequence.close_pair_review_active:
			impact_framing_last["close_pair_required"]=sequence.paired
			impact_framing_last["close_pair_handoff_reason"]=sequence.close_pair_handoff_reason
			impact_framing_last["close_pair_target_point_count"]=sequence.close_pair_target_points.size()
			close_pair_render_active=true;close_pair_render_required=sequence.paired
			close_pair_render_points=sequence.close_pair_target_points.duplicate()
			close_pair_render_tire_center=p;close_pair_render_tire_basis=tire_basis
			close_pair_render_tire_radius=subject_radius;close_pair_render_tire_width=tire_width
	else:ensure_framed(p)

func finish_impact_cinematic()->void:
	short_hero_ground_return_active=false
	close_pair_render_active=false;close_pair_render_required=false;close_pair_render_points.clear()
	hit_time=0.0
	water_shot=false
	post_hit_chase=2.0
	shot=Shot.SKATE if career_scale_framing and manual==0 else Shot.CHASE
	if shot==Shot.SKATE:
		if reachable_legacy_return and ExperimentalFeatures.runtime_requested(SkateCameraRig.REACHABLE_RETURN_FLAG):skate.resume_reachable_return(self)
		else:skate.resume(self)
	reachable_legacy_return=false;reachable_choice_valid=false
	shot_age=0.0
	initialized=true

func apply_cinematic_lens(dt: float,world: MountainWorld,mm: float,aperture: float,subject: Vector3,wide: bool,label: String,snap: bool=false) -> void:
	var depth:=maxf(.25,-to_local(subject).z)
	var adjusted_aperture:=aperture if wide else lerpf(9.0,aperture,clampf(lens_effect_strength,0.0,1.0))
	lens.step(dt,world.exposure,mm,adjusted_aperture,depth,wide,label,snap)
	if is_instance_valid(world.exposure):
		world.exposure.frustum_near=near
		world.exposure.frustum_far=far
	fov=lens.fov_degrees()

func ensure_framed(subject: Vector3) -> void:
	# A physical lens transition is narrower than a wide game FOV. Keep
	# the tire clear of the extreme viewport edges without snapping the
	# camera position, preserving ease and composition.
	var viewport_rect:=get_viewport().get_visible_rect()
	var viewport_size:=viewport_rect.size
	if viewport_size.x<=0.0 or viewport_size.y<=0.0: return
	var screen:=unproject_position(subject)
	var margin:=Vector2(viewport_size.x*.10,viewport_size.y*.13)
	var inside:=is_position_in_frustum(subject) and screen.x>=margin.x and screen.x<=viewport_size.x-margin.x and screen.y>=margin.y and screen.y<=viewport_size.y-margin.y
	if not inside:
		focal=focal.lerp(subject,.72)
		if position.distance_to(focal)>.1: look_at(focal,Vector3.UP)

func lens_snapshot() -> Dictionary:
	return lens.snapshot()

func restore_lens(data: Dictionary,world: MountainWorld) -> void:
	lens.restore(data,world.exposure)
	fov=lens.fov_degrees()
