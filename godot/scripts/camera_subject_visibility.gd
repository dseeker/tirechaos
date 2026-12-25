class_name CameraSubjectVisibility
extends RefCounted
## Final-pose line of sight guard. The original director keeps shot, lens,
## focus intention and smooth movement; only unsafe *actual* eyes are fixed.
## Never moves a tire, terrain, collider, target, time-scale or score.
static func allowed()->bool:return "--baseline-camera-los" not in OS.get_cmdline_user_args()
static func surface(world:MountainWorld,p:Vector3)->float:
	if world.regional_profile:
		var q:=Vector2(p.x,p.z);var profile:=world.regional_profile
		if q.x<profile.minimum.x or q.x>profile.maximum.x or q.y<profile.minimum.y or q.y>profile.maximum.y:
			return ScenicTerrainApron.height(q,profile)
	return world.surface_fx_height(p.x,p.z)
static func subject_point(world:MountainWorld,p:Vector3,radius:float)->Vector3:
	var q:=p+Vector3.UP*clampf(radius*.30+.12,.20,.42)
	q.y=maxf(q.y,surface(world,p)+.22)
	return q
static func ground_safe(world:MountainWorld,p:Vector3,margin:float)->Vector3:
	p.y=maxf(p.y,surface(world,p)+margin);return p
static func _resident_line(world:MountainWorld,a:Vector3,b:Vector3)->bool:
	# Actual Jolt is authoritative when the line traverses resident physical
	# chunks. A camera outside this local region also checks the authored
	# exact collision-height function so a missing collider cannot hide rock.
	var stream:=world.regional_stream
	if not is_instance_valid(stream):return true
	return stream.fine.has(stream._key(a)) and stream.fine.has(stream._key(b)) and stream.fine.has(stream._key(a.lerp(b,.5)))
static func line_test(camera:Camera3D,world:MountainWorld,origin:Vector3,eye:Vector3)->Dictionary:
	if not eye.is_finite() or not origin.is_finite():return {"clear":false,"hit_m":0.0,"samples":0}
	var distance:=origin.distance_to(eye)
	if distance<.20:return {"clear":false,"hit_m":0.0,"samples":0}
	var query:=PhysicsRayQueryParameters3D.create(origin,eye,1)
	query.hit_back_faces=true
	# The tire's layer is excluded (physical mass/pose untouched). Keep the
	# ray start above the actual ground; visible obstacles still block it.
	var hit:=camera.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():return {"clear":false,"hit_m":origin.distance_to(hit.position),"samples":0}
	var samples:=0
	if not _resident_line(world,origin,eye):
		var n:=clampi(ceili(distance/2.0),5,24)
		for i in range(1,n):
			var f:=float(i)/n;var q:=origin.lerp(eye,f);samples+=1
			if q.y<surface(world,q)+.04:return {"clear":false,"hit_m":distance*f,"samples":samples}
	return {"clear":true,"hit_m":distance,"samples":samples}
static func resolve(camera:Camera3D,world:MountainWorld,subject:Vector3,radius:float,desired:Vector3)->Dictionary:
	var margin:=clampf(radius*.35+.48,.53,1.10)
	var origin:=subject_point(world,subject,radius)
	var eye:=ground_safe(world,desired,margin)
	var initial:=line_test(camera,world,origin,eye)
	var queries:=1;var samples:int=initial.samples
	if initial.clear:return {"position":eye,"clear":true,"corrected":eye.distance_to(desired)>.001,"strategy":"ground_margin" if eye.distance_to(desired)>.001 else "unchanged","queries":queries,"samples":samples,"delta_m":eye.distance_to(desired)}
	# First preserve horizontal framing. Only height changes, and only until
	# actual physical visibility is established. No gratuitous orbit/cut.
	var best_eye:=eye;var best_fraction:float=float(initial.hit_m)/maxf(.001,origin.distance_to(eye))
	for lift in [.65,1.3,2.4,4.0,6.0,9.0,13.0,18.0]:
		var candidate:=ground_safe(world,eye+Vector3.UP*float(lift),margin);var tested:=line_test(camera,world,origin,candidate);queries+=1;samples+=int(tested.samples)
		if tested.clear:return {"position":candidate,"clear":true,"corrected":true,"strategy":"lift","queries":queries,"samples":samples,"delta_m":candidate.distance_to(desired)}
		var f:float=float(tested.hit_m)/maxf(.001,origin.distance_to(candidate))
		if f>best_fraction:best_fraction=f;best_eye=candidate
	# Bounded pull-in keeps the original azimuth. Avoid collapsing onto the
	# subject/giant carcass. If a ridge blocks the whole ray, choose a near
	# raised angle rather than leaving the eye behind a dark wall.
	var offset:=eye-origin;var min_radius:=maxf(.90,radius*1.6)
	for factor in [.82,.60,.40]:
		var base:=origin+offset*float(factor)
		if base.distance_to(origin)<min_radius:continue
		for lift in [0.0,2.0,5.0,9.0]:
			var candidate:=ground_safe(world,base+Vector3.UP*float(lift),margin);var tested:=line_test(camera,world,origin,candidate);queries+=1;samples+=int(tested.samples)
			if tested.clear:return {"position":candidate,"clear":true,"corrected":true,"strategy":"pull_in","queries":queries,"samples":samples,"delta_m":candidate.distance_to(desired)}
			var f:float=float(tested.hit_m)/maxf(.001,origin.distance_to(candidate))
			if f>best_fraction:best_fraction=f;best_eye=candidate
	# Last bounded overhead fallback avoids a vertical look_at singularity.
	var planar:=Vector3(offset.x,0,offset.z).normalized()
	if planar.length_squared()<.5:planar=Vector3.RIGHT
	for lift in [4.0,8.0,13.0,18.0]:
		var candidate:=ground_safe(world,origin+planar*maxf(radius*1.3,1.25)+Vector3.UP*maxf(float(lift),radius*2.4),margin)
		var tested:=line_test(camera,world,origin,candidate);queries+=1;samples+=int(tested.samples)
		if tested.clear:return {"position":candidate,"clear":true,"corrected":true,"strategy":"overhead","queries":queries,"samples":samples,"delta_m":candidate.distance_to(desired)}
		var f:float=float(tested.hit_m)/maxf(.001,origin.distance_to(candidate))
		if f>best_fraction:best_fraction=f;best_eye=candidate
	# Enclosed physical geometry can make every bounded candidate blocked.
	# Do not claim visibility; retain most open candidate above actual ground.
	return {"position":best_eye,"clear":false,"corrected":best_eye.distance_to(desired)>.001,"strategy":"bounded_unresolved","queries":queries,"samples":samples,"delta_m":best_eye.distance_to(desired)}
