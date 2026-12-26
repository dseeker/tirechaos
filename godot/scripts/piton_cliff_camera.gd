class_name PitonCliffCamera
extends RefCounted
## Native opt-in visual-only camera witness for measured rough cliff faces.
## Source physical height + actual Jolt sight, never tire or terrain writes.
static func active(world:MountainWorld)->bool:
	return world.regional_profile is PitonSurveyRegion and world.regional_profile.refined_art
static func eye_clearance(world:MountainWorld,p:Vector3)->float:
	var support:=world.surface_fx_height(p.x,p.z)
	for i in 8:
		var a:=TAU*float(i)/8.
		var q:=Vector2(p.x,p.z)+Vector2.from_angle(a)*1.25
		support=maxf(support,world.surface_fx_height(q.x,q.y))
	return p.y-support
static func eye_safe(world:MountainWorld,p:Vector3,margin:float=1.35)->Vector3:
	p.y+=maxf(0.,margin-eye_clearance(world,p))
	return p
static func _sight(camera:Camera3D,world:MountainWorld,p:Vector3,eye:Vector3,radius:float)->bool:
	return bool(CameraSubjectVisibility.line_test(camera,world,CameraSubjectVisibility.subject_point(world,p,radius),eye).clear)
static func resolve(camera:Camera3D,world:MountainWorld,p:Vector3,radius:float,forward:Vector3,side:Vector3,preferred:Vector3)->Dictionary:
	# Bounded real front/three-quarter candidates. A single appropriate open
	# view is preferred to placing a camera against the near cliff face.
	var size_scale:=clampf(sqrt(radius/.4),.84,1.9)
	var offsets:Array[Vector3]=[
		(preferred-p),
		(forward*5.2+side*3.8+Vector3.UP*2.7)*size_scale,
		(forward*5.2-side*3.8+Vector3.UP*2.7)*size_scale,
		(forward*3.7+side*5.6+Vector3.UP*4.)*size_scale,
		(forward*3.7-side*5.6+Vector3.UP*4.)*size_scale,
		(forward*2.6+side*2.1+Vector3.UP*7.)*size_scale,
	]
	var tests:=0
	var best:=Vector3.INF;var score:=INF
	for o in offsets:
		var eye:=eye_safe(world,p+o)
		var d:=eye.distance_to(p)
		if d<maxf(4.0,radius*3.0) or d>15.*size_scale:continue
		tests+=1
		if not _sight(camera,world,p,eye,radius):continue
		var candidate_score:=eye.distance_to(preferred)*.40+absf(d-7.5*size_scale)*.8
		if candidate_score<score:
			score=candidate_score;best=eye
	if best.is_finite():return {"position":best,"clear":true,"queries":tests,"eye_clearance_m":eye_clearance(world,best),"strategy":"piton_front_side"}
	var fallback:=CameraSubjectVisibility.resolve(camera,world,p,radius,eye_safe(world,p+Vector3.UP*7.0+forward*2.0))
	return {"position":fallback.position,"clear":fallback.clear,"queries":tests+int(fallback.queries),"eye_clearance_m":eye_clearance(world,fallback.position),"strategy":"piton_fallback"}
static func repair(camera:Camera3D,world:MountainWorld,p:Vector3,radius:float,forward:Vector3,side:Vector3,smoothed:Vector3,target:Vector3)->Dictionary:
	# Revalidate the actual eased frame, not only the destination. Source
	# geometry around eye is checked in all 8 directions, then real Jolt.
	var eye:=eye_safe(world,smoothed)
	var distance:=eye.distance_to(p)
	if distance>=maxf(3.5,radius*2.8) and _sight(camera,world,p,eye,radius):
		return {"position":eye,"clear":true,"queries":1,"eye_clearance_m":eye_clearance(world,eye),"strategy":"piton_eased_clear"}
	return resolve(camera,world,p,radius,forward,side,target)
