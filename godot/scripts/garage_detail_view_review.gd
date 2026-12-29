extends RefCounted
## Garage-only explicit camera inspection: control is available by default.
## Actual camera always opens in True Scale; explicit negative hides review control.
const FLAG:="--garage-detail-view-review"
const NEGATIVE:="--no-garage-detail-view-review"
const DETAIL_DIRECTION=Vector3(0.,.10,1.)
const DETAIL_SCREEN_FRACTION:=.92
const DETAIL_MIN_ASPECT:=1.0
static func requested(args:PackedStringArray,web_positive:=false,web_negative:=false)->bool:
	if NEGATIVE in args or web_negative:return false
	return true # positive remains a backward-compatible explicit request
static func enabled()->bool:
	var positive:=false;var negative:=false
	if OS.has_feature("web"):
		positive=JavaScriptBridge.eval("new URLSearchParams(location.search).get('garage-detail-view-review') === '1'")==true
		negative=JavaScriptBridge.eval("new URLSearchParams(location.search).get('no-garage-detail-view-review') === '1'")==true
	return requested(OS.get_cmdline_user_args(),positive,negative)

## Measure a conservative actual tire envelope once per explicit close-up.
## Padding covers the small class-specific chain/stud/tread fittings; sample
## the existing showcase yaw/orbit range. The fixed lens does not change.
## Frustum depth inequality keeps the actual padded corners in view.
static func camera_distance(box:AABB,aspect:float,fov:float,target_local:Vector3)->float:
	var direction:=DETAIL_DIRECTION.normalized()
	var right:=Vector3.UP.cross(direction).normalized()
	var up:=direction.cross(right).normalized()
	var tan_y:=tan(deg_to_rad(fov*.5))*DETAIL_SCREEN_FRACTION
	var tan_x:=tan_y*minf(DETAIL_MIN_ASPECT,maxf(.1,aspect))
	var pad:=maxf(.004,box.size.y*.04)
	var envelope:=box.grow(pad)
	var distance:=.15
	for step in 13:
		var yaw:=deg_to_rad(27.)+lerpf(-.48,.48,float(step)/12.)
		for corner in 8:
			var q:Vector3=(envelope.get_endpoint(corner)-target_local).rotated(Vector3.UP,yaw)
			var projected:=maxf(absf(q.dot(right))/tan_x,absf(q.dot(up))/tan_y)
			distance=maxf(distance,q.dot(direction)+projected)
	return distance*1.015
