class_name ImpactCinematic
extends RefCounted
## Camera-only dolly/orbit plan. Subject/contact nodes are actual gameplay
## objects; no body transforms, scores, physics forces or fake hits here.
const DURATION:=4.0
const SLOW_FACTOR:=0.30
const COOLDOWN:=4.5
var active:=false
var elapsed:=0.0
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
var fixed_anchor_release:=0.0
var anchor_mode:="fixed_contact"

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
	cooldown=0.0
	tracked=null
	bodies.clear()
	trigger_id=""
	fixed_anchor_release=0.0
	anchor_mode="fixed_contact"

func begin(cam:Camera3D,p:Vector3,point:Vector3,incoming:Vector3,target:Node3D=null,span:float=.55,id:String="")->bool:
	if active or cooldown>0.0 or not p.is_finite() or not point.is_finite():return false
	active=true
	elapsed=0.0
	marker_clock=0.0
	origin=point
	contact=point
	last_target=point
	last_focus=p
	tracked=target
	bodies.clear()
	fixed_anchor_release=0.0
	anchor_mode="fixed_contact" if _fixed_anchor() else "moving_subject"
	trigger_id=id
	anchor_span=clampf(span,.12,3.8)
	start_offset=cam.global_position-p
	start_focus_offset=cam.global_position-cam.global_basis.z*maxf(1.0,start_offset.length())-p
	initial_mm=clampf(12.0/tan(deg_to_rad(maxf(cam.fov,12.0))*.5),24.0,80.0)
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
	if active:elapsed=minf(DURATION,elapsed+maxf(0.0,dt))
	else:cooldown=maxf(0.0,cooldown-maxf(0.0,dt))

func stop()->void:
	active=false
	cooldown=COOLDOWN
	tracked=null
	bodies.clear()

func time_factor()->float:
	if not active:return 1.0
	var enter:=smoothstep(0.0,.16,elapsed)
	var leave:=smoothstep(2.95,DURATION,elapsed)
	return lerpf(1.0,SLOW_FACTOR,enter*(1.0-leave))

# Static scenery can span dozens of metres; its node origin is not the
# actual collision site. Keep the solver point. A moving actor, released
# fragment, or animatable wildlife proxy retains the original weighting.
func _fixed_anchor()->bool:
	for body in bodies:
		if is_instance_valid(body):return false
	return not is_instance_valid(tracked) or tracked is StaticBody3D

func _live_target(p:Vector3)->Vector3:
	var t:=contact
	if is_instance_valid(tracked) and not tracked is StaticBody3D:t=tracked.global_position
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

func terrain_safe(cam:Camera3D,terrain:Node3D,focus:Vector3,desired:Vector3,radius:float)->Vector3:
	var d:=desired
	var margin:=maxf(.65,radius*.35)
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

func pose(dt:float,cam:Camera3D,terrain:Node3D,p:Vector3,radius:float,chase_position:Vector3,chase_focus:Vector3,chase_mm:float)->Dictionary:
	last_target=last_target.lerp(_live_target(p),1.0-exp(-maxf(.001,dt)*9.0))
	var separation:=p.distance_to(last_target)
	var carry:=1.0-smoothstep(maxf(6.0,radius*6.0),maxf(16.0,radius*16.0),separation)
	# Keep the real immovable contact visible at the instant of impact,
	# then smoothly decouple it from a physically rebounding tyre. A
	# fixed wall/rock must not pull the camera farther away for four
	# seconds. Moving bodies/fragments retain the exact previous composition.
	var fixed:=_fixed_anchor()
	anchor_mode="fixed_contact" if fixed else "moving_subject"
	fixed_anchor_release=0.0
	if fixed:
		var timed:=smoothstep(.35,1.35,elapsed)
		var spatial:=smoothstep(maxf(.80,radius*2.0),maxf(2.40,radius*6.0),separation)*smoothstep(.10,.45,elapsed)
		fixed_anchor_release=maxf(timed,spatial)
		carry*=1.0-fixed_anchor_release
	var handoff:=smoothstep(2.9,DURATION,elapsed)
	paired=carry>.55 and handoff<.85
	var focus:=p.lerp(last_target,.48*carry*(1.0-handoff))
	var sweep:=smoothstep(.10,3.15,elapsed)
	var angle:=start_angle+orbit_sign*2.15*sweep
	var push:=smoothstep(.16,1.35,elapsed)
	var mm:=lerpf(34.0,57.0,push)
	mm=lerpf(mm,37.0,smoothstep(maxf(1.0,radius*2.0),maxf(5.5,radius*5.0),separation)*carry)
	var half_fov:=atan(12.0/mm)
	# Framing distance follows real tire scale and projected pair span,
	# not score tier or mass. Small bicycles get the same visible spectacle.
	var span:=maxf(radius,.12)+anchor_span*.55*(1.0-fixed_anchor_release)+separation*.47*carry
	var distance:=maxf(maxf(2.2,radius*6.2),span/maxf(.16,tan(half_fov))*1.12)*lerpf(1.18,.92,push)
	var dir:=Vector3(cos(angle),0,sin(angle))
	var dest:=focus+dir*distance+Vector3.UP*maxf(.80,distance*.25)
	var entrance:=smoothstep(0.0,.44,elapsed)
	dest=(p+start_offset).lerp(dest,entrance)
	focus=(p+start_focus_offset).lerp(focus,entrance)
	mm=lerpf(initial_mm,mm,entrance)
	dest=dest.lerp(chase_position,handoff)
	focus=focus.lerp(chase_focus,handoff)
	mm=lerpf(mm,chase_mm,handoff)
	dest=terrain_safe(cam,terrain,focus,dest,radius)
	last_focus=focus
	last_mm=mm
	return {"position":dest,"focus":focus,"mm":mm,"aperture":lerpf(3.0,9.0,handoff),"wide":handoff>.77,"target":last_target}

func snapshot(cam:Camera3D,p:Vector3)->Dictionary:
	return {"id":trigger_id,"elapsed_real_s":elapsed,"active":active,"factor":time_factor(),"position":LabTrace.vec(cam.global_position),"focus":LabTrace.vec(last_focus),"target":LabTrace.vec(last_target),"tire":LabTrace.vec(p),"target_distance_m":p.distance_to(last_target),"desired_focal_mm":last_mm,"fov":cam.fov,"paired":paired,"anchor_mode":anchor_mode,"fixed_anchor_release":fixed_anchor_release,"both_framed":cam.is_position_in_frustum(p) and cam.is_position_in_frustum(last_target)}
