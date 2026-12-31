class_name ImpactCinematic
extends RefCounted
## Camera-only dolly/orbit plan. Subject/contact nodes are actual gameplay
## objects; no body transforms, scores, physics forces or fake hits here.
const DURATION:=4.0
const SLOW_FACTOR:=0.30
const COOLDOWN:=4.5
const FIRST_CAREER_DURATION:=1.65
const FIRST_CAREER_FACTOR:=.52
var sequence_duration:float=DURATION
var sequence_factor:float=SLOW_FACTOR
var first_career_contact:bool=false
var active:=false
var elapsed:=0.0
var physics_previous_elapsed:=0.0
var physics_elapsed_ticks:=0
var cooldown:=0.0
var origin:=Vector3.ZERO
var contact:=Vector3.ZERO
var tracked:Node3D
var bodies:Array[Node3D]=[]
var start_offset:=Vector3.ZERO
var start_focus_offset:=Vector3.ZERO
var start_angle:=0.0
var orbit_sign:=1.0
var initial_mm:=28.0
var anchor_span:=.55
var last_target:=Vector3.ZERO
var last_focus:=Vector3.ZERO
var last_mm:=28.0
var paired:=false
var marker_clock:=0.0
var trigger_id:=""
var polar_started:=false
var polar_from_angle:=0.0
var polar_to_angle:=0.0
var handoff_safety:Dictionary={}
var handoff_probe:=SphereShape3D.new()
# Independent opt-in first cue composition state. Never changes the clock.
var close_pair_review_active:=false
var close_pair_handoff_phase:=-1.0
var close_pair_handoff_reason:=""
var close_pair_start_offset:=Vector3.ZERO
var close_pair_start_focus:=Vector3.ZERO
var close_pair_start_mm:=24.0
var close_pair_target_points:Array[Vector3]=[]
var close_pair_frame:Dictionary={}
var close_pair_phase:=0.0

# Actual display frame wall clock, independent from Engine.time_scale.
# Headless fixed-step tests use the deterministic unscaled engine frame;
# clamp suspended-tab gaps instead of teleporting the camera on resume.
static func frame_dt(delta:float,previous_usec:int)->Dictionary:
	var now:=Time.get_ticks_usec()
	var deterministic:=delta/maxf(Engine.time_scale,.01)
	var measured:=float(now-previous_usec)/1000000.0 if previous_usec>0 else deterministic
	var dt:=deterministic if DisplayServer.get_name()=="headless" else measured
	return {"dt":clampf(dt,0.0,.5),"now":now}

func reset()->void:
	active=false
	elapsed=0.0
	physics_previous_elapsed=0.0
	physics_elapsed_ticks=0
	cooldown=0.0
	sequence_duration=DURATION;sequence_factor=SLOW_FACTOR;first_career_contact=false
	tracked=null
	bodies.clear()
	trigger_id=""
	polar_started=false;handoff_safety.clear()
	close_pair_review_active=false;close_pair_handoff_phase=-1.;close_pair_handoff_reason="";close_pair_target_points.clear();close_pair_frame.clear();close_pair_phase=0.

func begin(cam:Camera3D,p:Vector3,point:Vector3,incoming:Vector3,target:Node3D=null,span:float=.55,id:String="",first_career:bool=false)->bool:
	if active or cooldown>0.0 or not p.is_finite() or not point.is_finite():return false
	active=true
	elapsed=0.0
	physics_previous_elapsed=0.0
	physics_elapsed_ticks=0
	first_career_contact=first_career
	close_pair_review_active=first_career and ExperimentalFeatures.runtime_requested(&"first_career_close_pair_review") and SkateCameraRig.handheld_enabled()
	close_pair_handoff_phase=-1.;close_pair_handoff_reason="";close_pair_target_points.clear();close_pair_frame.clear();close_pair_phase=0.
	sequence_duration=FIRST_CAREER_DURATION if first_career else DURATION
	sequence_factor=FIRST_CAREER_FACTOR if first_career else SLOW_FACTOR
	marker_clock=0.0
	origin=point
	contact=point
	last_target=point
	last_focus=p
	tracked=target
	bodies.clear()
	trigger_id=id
	polar_started=false;handoff_safety.clear()
	anchor_span=clampf(span,.12,3.8)
	start_offset=cam.global_position-p
	start_focus_offset=cam.global_position-cam.global_basis.z*maxf(1.0,start_offset.length())-p
	initial_mm=clampf(12.0/tan(deg_to_rad(maxf(cam.fov,12.0))*.5),18.0 if close_pair_review_active else 24.0,80.0)
	var radial:=cam.global_position-p.lerp(point,.5)
	if Vector2(radial.x,radial.z).length()<.02:radial=Vector3.RIGHT
	start_angle=atan2(radial.z,radial.x)
	orbit_sign=1.0 if Vector3(cos(start_angle),0,sin(start_angle)).cross(incoming).y>=0 else -1.0
	return true

func attach_fragments(point:Vector3,fragments:Array)->void:
	# A later chain hit cannot steal the focus of a running sequence.
	if not active or point.distance_to(origin)>1.1:return
	bodies.clear()
	for part in fragments:
		if part is Node3D and is_instance_valid(part):bodies.append(part)

func step_clock(dt:float)->void:
	if active:elapsed=minf(sequence_duration,elapsed+maxf(0.0,dt))
	else:cooldown=maxf(0.0,cooldown-maxf(0.0,dt))

# Authoritative real-time clock for optional physics-tick owned mode.
# The render camera may interpolate these values but never mutates them.
func step_physics_clock(real_step:float)->void:
	physics_previous_elapsed=elapsed
	if active:
		physics_elapsed_ticks+=1
		elapsed=minf(sequence_duration,float(physics_elapsed_ticks)*real_step)
	else:cooldown=maxf(0.,cooldown-maxf(0.,real_step))

func interpolated_elapsed(fraction:float)->float:
	return lerpf(physics_previous_elapsed,elapsed,clampf(fraction,0.,1.))

func stop()->void:
	active=false
	cooldown=COOLDOWN
	tracked=null
	bodies.clear()
	close_pair_review_active=false;close_pair_target_points.clear();close_pair_frame.clear()

func phase_elapsed()->float:
	return elapsed*DURATION/sequence_duration if first_career_contact else elapsed

func time_factor()->float:
	if not active:return 1.0
	var phase:=phase_elapsed()
	var enter:=smoothstep(0.0,.16,phase)
	var leave:=smoothstep(2.95,DURATION,phase)
	return lerpf(1.0,sequence_factor,enter*(1.0-leave))

func _live_target(p:Vector3)->Vector3:
	var t:=contact
	if is_instance_valid(tracked):t=tracked.global_position
	if not bodies.is_empty():
		var total:=Vector3.ZERO
		var weight:=0.0
		for body in bodies:
			if not is_instance_valid(body) or not body.global_position.is_finite():continue
			# Actual nearby moving fragments dominate, distant shards don't
			# make the camera abandon the tire.
			var w:=1.0/maxf(1.0,body.global_position.distance_to(p))
			total+=body.global_position*w
			weight+=w
		if weight>.0001:t=total/weight
	return t if t.is_finite() else last_target

func terrain_safe(cam:Camera3D,terrain:Node3D,focus:Vector3,desired:Vector3,radius:float,margin_override:float=-1.0)->Vector3:
	var d:=desired
	var margin:=maxf(.65,radius*.35) if margin_override<0.0 else margin_override
	d.y=maxf(d.y,float(terrain.call("height",d.x,d.z))+margin)
	# DEM/terrain is authoritative even when collision chunks stream.
	var ray_start:=focus+Vector3.UP*.20
	for iteration in 3:
		var lift:=0.0
		for i in range(1,13):
			var t:=float(i)/13.0
			var q:=ray_start.lerp(d,t)
			lift=maxf(lift,(float(terrain.call("height",q.x,q.z))+minf(.30,margin*t)-q.y)/t)
		if lift>.02:d.y+=lift
		if cam.get_world_3d()==null:break
		var ray:=PhysicsRayQueryParameters3D.create(ray_start,d,1)
		var hit:=cam.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():break
		# Prefer a raised clean angle instead of an abrupt short camera
		# caused by a tree/rock in the line of sight.
		d.y+=maxf(.8,margin)
	d.y=maxf(d.y,float(terrain.call("height",d.x,d.z))+margin)
	return d

# In the career cinematic the normal Skate eye may be on the opposite
# side of the tire. A Cartesian chord passes through the rolling carcass.
# Unwrap azimuth continuously and interpolate actual offset radius instead.
static func _polar_between(a:Vector3,b:Vector3,p:Vector3,t:float,min_radius:float=0.0)->Vector3:
	var va:=a-p;var vb:=b-p
	var ra:=Vector2(va.x,va.z).length();var rb:=Vector2(vb.x,vb.z).length()
	var aa:=atan2(va.z,va.x);var ab:=atan2(vb.z,vb.x)
	var azimuth:=lerp_angle(aa,ab,t)
	var radial:=maxf(min_radius,lerpf(ra,rb,t))
	return p+Vector3(cos(azimuth)*radial,lerpf(va.y,vb.y,t),sin(azimuth)*radial)

func _handoff_query(p:Vector3,motion:Vector3=Vector3.ZERO)->PhysicsShapeQueryParameters3D:
	handoff_probe.radius=.16
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=handoff_probe;query.transform=Transform3D(Basis.IDENTITY,p);query.motion=motion
	query.collision_mask=15;query.collide_with_bodies=true;query.collide_with_areas=false
	return query

func _handoff_arc_clear(cam:Camera3D,terrain:Node3D,p:Vector3,start:Vector3,dest:Vector3,minimum:float)->Dictionary:
	var space:=cam.get_world_3d().direct_space_state
	var a:=start-p;var b:=dest-p
	var turn:=absf(Vector2(a.x,a.z).angle_to(Vector2(b.x,b.z)))
	var count:=clampi(ceili(maxf(turn/deg_to_rad(12.0),start.distance_to(dest)/.65)),1,20)
	var previous:=start
	for i in range(1,count+1):
		var step:=_polar_between(start,dest,p,float(i)/float(count))
		if Vector2(step.x-p.x,step.z-p.z).length()<minimum-.025 or step.y<float(terrain.call("height",step.x,step.z))+.17:
			return {"clear":false,"samples":i,"reason":"subject_or_ground"}
		if not space.intersect_shape(_handoff_query(step),1).is_empty():return {"clear":false,"samples":i,"reason":"sphere_overlap"}
		var swept:=space.cast_motion(_handoff_query(previous,step-previous))
		if swept.size()>=2 and swept[0]<.999:return {"clear":false,"samples":i,"reason":"swept_collision"}
		previous=step
	return {"clear":true,"samples":count,"reason":"clear"}

func _career_handoff(cam:Camera3D,terrain:Node3D,p:Vector3,focus:Vector3,orbit:Vector3,target:Vector3,t:float,radius:float,width:float,operator_eye:float=SkateCameraRig.EYE_M)->Vector3:
	var a:=orbit-p;var b:=target-p
	var raw_a:=atan2(a.z,a.x);var raw_b:=atan2(b.z,b.x)
	if not polar_started:
		polar_from_angle=raw_a;polar_to_angle=raw_a+wrapf(raw_b-raw_a,-PI,PI);polar_started=true
	else:
		polar_from_angle+=wrapf(raw_a-polar_from_angle,-PI,PI)
		polar_to_angle+=wrapf(raw_b-polar_to_angle,-PI,PI)
	var azimuth:=lerpf(polar_from_angle,polar_to_angle,t)
	var minimum:=sqrt(radius*radius+width*width*.25)+.20
	var radial:=maxf(minimum,lerpf(Vector2(a.x,a.z).length(),Vector2(b.x,b.z).length(),t))
	var desired:=p+Vector3(cos(azimuth)*radial,lerpf(a.y,b.y,t),sin(azimuth)*radial)
	# Keep normal orbit clearance until the actual .46 m Skate destination.
	# Terrain/physical obstruction may require a documented temporary lift.
	var margin:=lerpf(maxf(.65,radius*.35),operator_eye,t)
	var dest:=terrain_safe(cam,terrain,focus,desired,radius,margin)
	var path:=_handoff_arc_clear(cam,terrain,p,cam.global_position,dest,minimum)
	var strategy:="polar"
	if not path.clear:
		for lift in [.35,.70,1.4,2.4,3.8]:
			var candidate:=terrain_safe(cam,terrain,focus,dest+Vector3.UP*float(lift),radius,margin)
			var tested:=_handoff_arc_clear(cam,terrain,p,cam.global_position,candidate,minimum)
			if tested.clear:dest=candidate;path=tested;strategy="polar_lift";break
	if not path.clear:
		# A blocked path is not a license to cut through debris. Hold the
		# current safe eye and retry the physical arc on the next display frame.
		var current:=cam.global_position
		if Vector2(current.x-p.x,current.z-p.z).length()>=minimum and current.y>=float(terrain.call("height",current.x,current.z))+.17 and cam.get_world_3d().direct_space_state.intersect_shape(_handoff_query(current),1).is_empty():
			dest=current;strategy="polar_blocked_hold"
		else:strategy="polar_unresolved"
	var sphere_clear:=cam.get_world_3d().direct_space_state.intersect_shape(_handoff_query(dest),1).is_empty()
	handoff_safety={"strategy":strategy,"sphere_clear":sphere_clear,"arc_clear":path.clear,"arc_samples":path.samples,"reason":path.reason,"minimum_subject_radius_m":minimum,"horizontal_m":Vector2(dest.x-p.x,dest.z-p.z).length(),"desired_azimuth_deg":rad_to_deg(azimuth),"destination_error_m":dest.distance_to(target)}
	return dest

# The current visible source target/attached fragments, not a fictional
# contact-centre proxy. AABB corners conservatively enclose actual meshes.
func _visible_pair_points()->Array[Vector3]:
	var points:Array[Vector3]=[]
	var nodes:Array[Node3D]=[]
	if is_instance_valid(tracked):nodes.append(tracked)
	for node in bodies:
		if is_instance_valid(node) and not nodes.has(node):nodes.append(node)
	for node in nodes:
		var meshes:Array[Node]=node.find_children("*","MeshInstance3D",true,false)
		if node is MeshInstance3D:meshes.push_front(node)
		for child in meshes:
			var mesh:=child as MeshInstance3D
			if not is_instance_valid(mesh) or not mesh.is_visible_in_tree() or mesh.mesh==null:continue
			var box:=mesh.get_aabb()
			for i in 8:
				var point:=mesh.global_transform*box.get_endpoint(i)
				if point.is_finite():points.append(point)
	return points

func _pair_bounds_center(points:Array[Vector3])->Vector3:
	var lo:=Vector3(INF,INF,INF);var hi:=Vector3(-INF,-INF,-INF)
	for point in points:lo=lo.min(point);hi=hi.max(point)
	return (lo+hi)*.5

# Conservative axial/lateral enclosure predicts an actual close camera
# distance; the real projected mesh corners and tire cylinder are checked
# again after the lens moves. No target/mesh/physics state is changed.
func _close_pair_distance(cam:Camera3D,p:Vector3,focus:Vector3,dir:Vector3,radius:float,width:float,mm:float)->float:
	var viewport:=cam.get_viewport().get_visible_rect().size
	var aspect:=viewport.x/maxf(1.,viewport.y)
	var tan_v:=12./maxf(mm,1.)
	var tan_h:=tan_v*aspect
	var right:=dir.cross(Vector3.UP).normalized()
	var r:=sqrt(radius*radius+width*width*.25)*1.045
	var offset:=p-focus
	var need:=offset.dot(dir)+r+maxf((absf(offset.dot(right))+r)/maxf(.1,tan_h),(absf(offset.y)+r)/maxf(.1,tan_v))
	for point in close_pair_target_points:
		offset=point-focus
		var required:=offset.dot(dir)+maxf(absf(offset.dot(right))/maxf(.1,tan_h),absf(offset.y)/maxf(.1,tan_v))
		need=maxf(need,required)
	return maxf(1.7,need*1.14)

func release_close_pair(cam:Camera3D,p:Vector3,reason:String)->void:
	if close_pair_handoff_phase>=0.:return
	close_pair_handoff_phase=close_pair_phase
	close_pair_handoff_reason=reason
	close_pair_start_offset=cam.global_position-p
	close_pair_start_focus=last_focus-p
	close_pair_start_mm=clampf(12./tan(deg_to_rad(maxf(cam.fov,12.))*.5),18.,80.)
	paired=false

func _pose_close_pair(dt:float,cam:Camera3D,terrain:Node3D,p:Vector3,radius:float,chase_position:Vector3,chase_focus:Vector3,chase_mm:float,width:float,phase:float)->Dictionary:
	close_pair_phase=phase
	close_pair_target_points=_visible_pair_points()
	var separation:=p.distance_to(last_target)
	var sweep:=smoothstep(.10,3.15,phase)
	var angle:=start_angle+orbit_sign*1.15*sweep
	var dir:=Vector3(cos(angle),0.,sin(angle))
	var push:=smoothstep(.16,1.35,phase)
	var preferred_mm:=lerpf(38.,52.,push)
	var target_center:=_pair_bounds_center(close_pair_target_points) if not close_pair_target_points.is_empty() else last_target
	var focus:=p.lerp(target_center,.40)
	var mm:=preferred_mm
	var distance:=0.
	var readable:=false
	# Keep the real tire large enough to read. A pair demanding a spectator
	# pullback is deliberately handed over, not falsely marked paired.
	for focal_candidate in [preferred_mm,minf(preferred_mm,42.),minf(preferred_mm,36.),minf(preferred_mm,30.)]:
		mm=float(focal_candidate)
		distance=maxf(lerpf(2.55,2.1,push),_close_pair_distance(cam,p,focus,dir,radius,width,mm))
		var max_readable:=maxf(2.6,minf(4.5,radius/(.14*12./mm)))
		if distance<=max_readable:readable=true;break
	if close_pair_handoff_phase<0.:
		if close_pair_target_points.is_empty():release_close_pair(cam,p,"no_visible_target_mesh")
		elif separation>maxf(1.9,radius*8.5):release_close_pair(cam,p,"actual_pair_separation")
		elif not readable:release_close_pair(cam,p,"pair_requires_spectator_pullback")
		elif phase>=2.65:release_close_pair(cam,p,"authored_follow_through")
	var dest:=focus+dir*distance+Vector3.UP*maxf(.55,distance*.25)
	var entrance:=smoothstep(0.,.44,phase)
	dest=(p+start_offset).lerp(dest,entrance)
	focus=(p+start_focus_offset).lerp(focus,entrance)
	mm=lerpf(initial_mm,mm,entrance)
	var handoff:=0.
	if close_pair_handoff_phase>=0.:
		handoff=smoothstep(close_pair_handoff_phase,DURATION,phase)
		focus=(p+close_pair_start_focus).lerp(chase_focus,handoff)
		mm=lerpf(close_pair_start_mm,chase_mm,handoff)
		dest=_career_handoff(cam,terrain,p,focus,p+close_pair_start_offset,chase_position,handoff,radius,width,SkateCameraRig.HANDHELD_EYE_M)
	else:
		dest=terrain_safe(cam,terrain,focus,dest,radius)
	paired=close_pair_handoff_phase<0.
	last_focus=focus;last_mm=mm
	return {"position":dest,"focus":focus,"mm":mm,"aperture":lerpf(3.,9.,handoff),"wide":handoff>.77,"target":last_target}

func pose(dt:float,cam:Camera3D,terrain:Node3D,p:Vector3,radius:float,chase_position:Vector3,chase_focus:Vector3,chase_mm:float,polar_handoff:bool=false,tire_width:float=0.0,render_elapsed:float=-1.0)->Dictionary:
	last_target=last_target.lerp(_live_target(p),1.0-exp(-maxf(.001,dt)*9.0))
	var separation:=p.distance_to(last_target)
	var phase:=phase_elapsed() if render_elapsed<0. else (render_elapsed*DURATION/sequence_duration if first_career_contact else render_elapsed)
	if close_pair_review_active:return _pose_close_pair(dt,cam,terrain,p,radius,chase_position,chase_focus,chase_mm,tire_width,phase)
	var carry:=1.0-smoothstep(maxf(6.0,radius*6.0),maxf(16.0,radius*16.0),separation)
	var handoff:=smoothstep(2.9,DURATION,phase)
	paired=carry>.55 and handoff<.85
	var focus:=p.lerp(last_target,.48*carry*(1.0-handoff))
	var sweep:=smoothstep(.10,3.15,phase)
	var angle:=start_angle+orbit_sign*(1.15 if first_career_contact else 2.15)*sweep
	var push:=smoothstep(.16,1.35,phase)
	var mm:=lerpf(42.0,65.0,push) if first_career_contact else lerpf(34.0,57.0,push)
	mm=lerpf(mm,37.0,smoothstep(maxf(1.0,radius*2.0),maxf(5.5,radius*5.0),separation)*carry)
	var half_fov:=atan(12.0/mm)
	# Framing distance follows real tire scale and projected pair span,
	# not score tier or mass. Small bicycles get the same visible spectacle.
	var span:=maxf(radius,.12)+anchor_span*.55+separation*.47*carry
	var minimum_eye:=maxf(1.15,radius*4.8) if first_career_contact else maxf(2.2,radius*6.2)
	var distance:=maxf(minimum_eye,span/maxf(.16,tan(half_fov))*1.12)*lerpf(1.18,.92,push)
	var dir:=Vector3(cos(angle),0,sin(angle))
	var dest:=focus+dir*distance+Vector3.UP*maxf(.55 if first_career_contact else .80,distance*.25)
	var entrance:=smoothstep(0.0,.44,phase)
	dest=(p+start_offset).lerp(dest,entrance)
	focus=(p+start_focus_offset).lerp(focus,entrance)
	mm=lerpf(initial_mm,mm,entrance)
	focus=focus.lerp(chase_focus,handoff)
	mm=lerpf(mm,chase_mm,handoff)
	if polar_handoff and handoff>0.0:
		var operator_eye:=SkateCameraRig.HANDHELD_EYE_M if not first_career_contact and SkateCameraRig.handheld_enabled() and ExperimentalFeatures.runtime_requested(&"skate_all_impact_return_review") else SkateCameraRig.EYE_M
		dest=_career_handoff(cam,terrain,p,focus,dest,chase_position,handoff,radius,tire_width,operator_eye)
	else:
		dest=terrain_safe(cam,terrain,focus,dest.lerp(chase_position,handoff),radius)
	last_focus=focus
	last_mm=mm
	return {"position":dest,"focus":focus,"mm":mm,"aperture":lerpf(3.0,9.0,handoff),"wide":handoff>.77,"target":last_target}

func snapshot(cam:Camera3D,p:Vector3)->Dictionary:
	var result:Dictionary={"id":trigger_id,"elapsed_real_s":elapsed,"active":active,"factor":time_factor(),"position":LabTrace.vec(cam.global_position),"focus":LabTrace.vec(last_focus),"target":LabTrace.vec(last_target),"tire":LabTrace.vec(p),"target_distance_m":p.distance_to(last_target),"desired_focal_mm":last_mm,"fov":cam.fov,"paired":paired,"both_framed":cam.is_position_in_frustum(p) and cam.is_position_in_frustum(last_target)}
	if first_career_contact:result["first_career_contact"]=true;result["duration_real_s"]=sequence_duration
	if close_pair_review_active:
		result["close_pair_required"]=paired;result["close_pair_handoff_phase"]=close_pair_handoff_phase;result["close_pair_handoff_reason"]=close_pair_handoff_reason
		result["close_pair_composition"]="close_pair" if paired else "tire_handoff"
		result["close_pair_target_point_count"]=close_pair_target_points.size();result["close_pair_frame"]=close_pair_frame.duplicate()
		var points_json:Array=[]
		for point in close_pair_target_points:points_json.append(LabTrace.vec(point))
		result["close_pair_actual_target_points"]=points_json
	if not handoff_safety.is_empty():result["handoff_safety"]=handoff_safety.duplicate()
	return result
