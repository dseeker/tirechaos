class_name GroundEyeCamera
extends RefCounted
## Human-eye reference mount, in actual world metres. Normal READY and
## ground CHASE retain one lens, horizontal radius and eye height for every
## catalog tire. A physical obstruction can change azimuth or invoke a
## documented safety exception, never normalize by subject radius.
const EYE_M:=1.68
const DISTANCE_M:=7.5
const FOCAL_MM:=24.0
const SIDE_ANGLE:=26.0
static func height(terrain:Node3D,p:Vector3)->float:
	return CameraSubjectVisibility.surface(terrain,p) if terrain is MountainWorld else float(terrain.call("height",p.x,p.z))

static func planar(direction:Vector3)->Vector3:
	var d:=Vector3(direction.x,0.0,direction.z)
	return d.normalized() if d.length_squared()>.001 else Vector3.RIGHT

static func eye(terrain:Node3D,subject:Vector3,forward:Vector3,turn:float=0.0,eye_m:float=EYE_M,distance:float=DISTANCE_M)->Vector3:
	var f:=planar(forward)
	var offset:=(-f).rotated(Vector3.UP,deg_to_rad(SIDE_ANGLE+turn))*distance
	var result:=subject+offset
	result.y=height(terrain,result)+eye_m
	return result

static func line_clear(cam:Camera3D,terrain:Node3D,subject:Vector3,desired:Vector3)->bool:
	var origin:=subject
	origin.y=maxf(origin.y,height(terrain,origin)+.16)
	var q:=PhysicsRayQueryParameters3D.create(origin,desired,1)
	q.hit_back_faces=true
	if not cam.get_world_3d().direct_space_state.intersect_ray(q).is_empty():return false
	# Actual authored height, including unloaded DEM collision chunks.
	for i in range(1,13):
		var pos:=origin.lerp(desired,float(i)/13.0)
		if pos.y<height(terrain,pos)+.08:return false
	return true

static func fixed_pose(cam:Camera3D,terrain:Node3D,subject:Vector3,forward:Vector3,eye_m:float=EYE_M,distance:float=DISTANCE_M)->Dictionary:
	# Same-height alternatives first. Preserve physical distance whenever
	# a nearby ridge/tree blocks the preferred behind-three-quarter view.
	var best:=eye(terrain,subject,forward,0.0,eye_m,distance)
	for turn in [0.0,-32.0,32.0,-68.0,68.0,-112.0,112.0]:
		var candidate:=eye(terrain,subject,forward,turn,eye_m,distance)
		if line_clear(cam,terrain,subject,candidate):return {"position":candidate,"clear":true,"exception":absf(turn)>.01,"strategy":"fixed" if absf(turn)<.01 else "fixed_azimuth","requested_eye_m":eye_m,"requested_distance_m":distance}
	# Emergency lift, bounded, independent of subject radius.
	for lift in [.5,1.0,2.0,4.0,7.0]:
		var candidate:=best+Vector3.UP*float(lift)
		if line_clear(cam,terrain,subject,candidate):return {"position":candidate,"clear":true,"exception":true,"strategy":"obstruction_lift","requested_eye_m":eye_m,"requested_distance_m":distance}
	return {"position":best,"clear":false,"exception":true,"strategy":"obstruction_unresolved","requested_eye_m":eye_m,"requested_distance_m":distance}

static func telemetry(terrain:Node3D,eye_position:Vector3,subject:Vector3,pose:Dictionary)->Dictionary:
	var delta:=subject-eye_position
	return {"eye_m":eye_position.y-height(terrain,eye_position),"horizontal_m":Vector2(delta.x,delta.z).length(),"aim_pitch_deg":rad_to_deg(atan2(delta.y,Vector2(delta.x,delta.z).length())),"strategy":pose.get("strategy",""),"exception":pose.get("exception",false),"clear":pose.get("clear",false)}
