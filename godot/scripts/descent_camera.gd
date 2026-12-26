class_name DescentCamera
extends Camera3D
# A rule-based shot director; priorities and hold times prevent frantic cuts.
enum Shot { DIRECTOR, CHASE, GOPRO, DRONE, OVERHEAD, HERO, LAUNCH, FORMATION }
const LABELS:=["AUTO DIRECTOR","CHASE","GOPRO","DRONE","OVERHEAD","HERO","LAUNCH","FORMATION DRONE"]
var manual:=0
var formation:=preload("res://scripts/formation_drone.gd").new()
const CYCLE_ORDER:=[Shot.DIRECTOR,Shot.CHASE,Shot.FORMATION,Shot.GOPRO,Shot.DRONE,Shot.OVERHEAD,Shot.HERO,Shot.LAUNCH]
var subject_radius:=.40
const ImpactFrame=preload("res://scripts/impact_framing.gd")
var impact_framing_last:Dictionary={}
# Shared world-scale presentation for the real-SI career.
var career_scale_framing:=false
var shot:=Shot.LAUNCH
var hit_time:=0.0
var shot_age:=0.0
var initialized:=false
var focal:=Vector3.ZERO
var hit_point:=Vector3.ZERO
var post_hit_chase:=0.0
var last_forward:=Vector3.RIGHT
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
var dingle_close_active:=false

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
	return {"interest":interest_id,"confidence":interest_score,"eta_s":interest_eta,"anchor":LabTrace.vec(gopro_anchor),"anchored":gopro_anchored,"formation":formation.snapshot(),"camera_visibility":visibility_last,"visibility_corrections":visibility_corrections,"visibility_unresolved":visibility_unresolved,"impact_envelope":impact_framing_last}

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

func update_camera(delta: float, p: Vector3,v: Vector3, running: bool, world: MountainWorld) -> void:
	var real_dt:=minf(delta,0.12)
	if world.regional_profile is IrishDingleSourcePilot and "--irish-dingle-close-view" in OS.get_cmdline_user_args() and "--no-irish-dingle-close-view" not in OS.get_cmdline_user_args() and manual in [Shot.DIRECTOR,Shot.CHASE] and hit_time<=0.0:
		_dingle_close(real_dt,p,v,running,world)
		return
	dingle_close_active=false
	if manual==Shot.FORMATION:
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
			last_forward=last_forward.slerp(goal,steer).normalized()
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
	if manual!=0: desired=manual as Shot
	elif running:
		if hit_time>0.0: desired=Shot.HERO
		elif post_hit_chase>0.0: desired=Shot.CHASE
		elif aerial_hold>0.0 or (clearance>2.0 and v.length()>10.0): desired=Shot.DRONE
		elif not reduce_motion and shot==Shot.GOPRO and gopro_anchored and shot_age<1.65 and p.distance_to(gopro_anchor)<19.0:
			desired=Shot.GOPRO
		elif not reduce_motion and shot==Shot.CHASE and shot_age>2.7 and v.length()>7.0 and interest_score>.65 and interest_eta>.75 and clearance<1.8 and gopro_cooldown<=0.0:
			if _trackside_anchor(p,forward,side,world):
				gopro_anchored=true
				desired=Shot.GOPRO
		else: desired=Shot.CHASE
	if desired!=shot and (shot_age>1.3 or desired==Shot.HERO or (desired==Shot.DRONE and fast_drop) or (shot==Shot.HERO and hit_time<=0.0) or not running):
		if shot==Shot.GOPRO:
			gopro_cooldown=5.0
			gopro_anchored=false
		shot=desired
		shot_age=0.0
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

# Dingle explicit native close practical camera. Actual subject radius and
# measured physical source/stone ray are used without moving gameplay bodies.
# Both source-art A/B arms use this exact camera; all other stages unchanged.
func _dingle_close(dt:float,p:Vector3,v:Vector3,running:bool,world:MountainWorld)->void:
	var horizontal:=Vector3(v.x,0.,v.z)
	if horizontal.length()>.5:
		var target:=horizontal.normalized()
		last_forward=target if not dingle_close_active else last_forward.slerp(target,1.-exp(-dt*8.)).normalized()
	var forward:=last_forward.normalized()
	var side:=forward.cross(Vector3.UP).normalized()
	var radius:=maxf(.1,subject_radius)
	var chase_dist:=maxf(1.48,radius*6.)
	var lead:=radius*.85
	var eye:=p-forward*chase_dist+side*chase_dist*.80
	eye.y=maxf(p.y+radius*.55,world.height(eye.x,eye.z)+maxf(.22,radius*.55))
	var focus:=p+forward*lead
	var start:=p+Vector3.UP*maxf(.1,radius*.40)
	var query:=PhysicsRayQueryParameters3D.create(start,eye,1)
	var collision:=get_world_3d().direct_space_state.intersect_ray(query)
	if not collision.is_empty():
		eye=collision.position+(start-eye).normalized()*.13+Vector3.UP*.14
	eye.y=maxf(eye.y,world.height(eye.x,eye.z)+maxf(.18,radius*.48))
	var snap:=not dingle_close_active or not initialized or position.distance_to(p)>15.
	var smooth:=1.-exp(-dt*15.)
	position=eye if snap else position.lerp(eye,smooth)
	position.y=maxf(position.y,world.height(position.x,position.z)+maxf(.18,radius*.48))
	focal=focus if snap else focal.lerp(focus,smooth)
	if position.distance_to(focal)>.08:look_at(focal,Vector3.UP)
	shot=Shot.CHASE if running else Shot.LAUNCH
	last_clearance=maxf(0.,p.y-world.height(p.x,p.z))
	apply_cinematic_lens(dt,world,36.,8.,p,true,"DINGLE_CLOSE_CHASE",snap)
	initialized=true
	dingle_close_active=true

func update_impact_cinematic(sequence:ImpactCinematic,dt:float,p:Vector3,v:Vector3,world:MountainWorld,tire_basis:Basis=Basis.IDENTITY,tire_width:float=.25)->void:
	var real_dt:=minf(dt,.12)
	var horizontal:=Vector3(v.x,0,v.z)
	if horizontal.length()>1.0:
		last_forward=EverestScaleDirector.smooth_planar_heading(last_forward,horizontal,1.0-exp(-real_dt*6.2))
	var forward:=last_forward
	var side:=forward.cross(Vector3.UP)
	var scale_factor:=clampf(sqrt(subject_radius/.4),.52,2.4)
	var chase_focus:=p+(forward*clampf(1.15+v.length()*.083,1.5,3.8)+Vector3.UP*clampf(v.y*.03,-.75,.65)+side*.55)*scale_factor
	var chase:=chase_focus+(-forward*(4.8+minf(4.0,v.length()*.13))+Vector3.UP*(2.25+minf(.65,v.length()*.028))+side*2.15)*scale_factor
	var data:=sequence.pose(dt,self,world,p,subject_radius,chase,chase_focus,clampf(29.0-v.length()*.20,24.0,29.0))
	global_position=data.position
	ensure_subject_visible(world,p)
	focal=data.focus
	var aim:=focal-global_position
	if aim.length()>.1:look_at(focal,Vector3.UP if absf(aim.normalized().dot(Vector3.UP))<.995 else forward)
	shot=Shot.HERO
	initialized=true
	apply_cinematic_lens(real_dt,world,data.mm,data.aperture,p.lerp(data.target,.35 if sequence.paired else 0.0),data.wide,"IMPACT_MOVING_ORBIT")
	if career_scale_framing:
		impact_framing_last=ImpactFrame.fit(self,focal,p,tire_basis,subject_radius,tire_width,lens)
		focal=impact_framing_last.focus
		impact_framing_last.erase("focus")
	else:ensure_framed(p)

func finish_impact_cinematic()->void:
	hit_time=0.0
	water_shot=false
	post_hit_chase=2.0
	shot=Shot.CHASE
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
