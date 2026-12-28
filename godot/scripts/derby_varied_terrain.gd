class_name DerbyVariedTerrain
extends RefCounted
## First-course recordless physics review. Real heightfield only: no force,
## steering, hidden rail, wall, injected speed or scripted result.
const FLAG:="--derby-varied-terrain-review"
const NEGATIVE:="--no-derby-varied-terrain-review"
const REVISION:=4
static func requested(args:PackedStringArray,web_positive:=false,web_negative:=false)->bool:
	if NEGATIVE in args or web_negative:return false
	return FLAG in args or web_positive
static func enabled()->bool:
	var positive:=false;var negative:=false
	if OS.has_feature("web"):
		positive=JavaScriptBridge.eval("new URLSearchParams(location.search).get('derby-varied-terrain-review') === '1'")==true
		negative=JavaScriptBridge.eval("new URLSearchParams(location.search).get('no-derby-varied-terrain-review') === '1'")==true
	return requested(OS.get_cmdline_user_args(),positive,negative)

static func gaussian(x:float,mean:float,width:float)->float:return exp(-pow((x-mean)/width,2.0))
static func relief(x:float,z:float,length:float)->float:
	# Shared collision/render terrain heights. Wavelengths are resolved by
	# optional 1m physical mesh. The center is gentler, flanks offer more
	# abrupt angled ridges; no discontinuities or unmodeled wall colliders.
	var taper:=smoothstep(-2.0,12.0,x)*(1.0-smoothstep(length-28.0,length-3.0,x))
	var side:=smoothstep(1.0,10.0,absf(z));var y:=0.0
	# Low longitudinal rolling shelves alternating between sides; the
	# raised cross-course rollers have real pitch and bank response.
	for a in [Vector3(24.0,5.3,.46),Vector3(79.0,8.0,.62),Vector3(143.0,11.0,.73),Vector3(208.0,8.0,.53),Vector3(287.0,10.0,.81),Vector3(366.0,9.0,.68),Vector3(435.0,12.0,.75),Vector3(509.0,10.0,.58),Vector3(579.0,11.0,.70)]:
		var skew:=z*(.40*sin(a.x*.045));y+=a.z*gaussian(x+skew,a.x,a.y)
	# Local side banks and small offset rollers with a lower shared center.
	for a in [Vector4(32.0,-5.7,4.2,1.10),Vector4(56.0,7.8,4.8,1.20),Vector4(121.0,-9.8,7.0,1.25),Vector4(169.0,8.0,5.0,1.18),Vector4(247.0,-7.0,6.0,1.36),Vector4(322.0,10.0,7.0,1.18),Vector4(396.0,-9.0,6.5,1.32),Vector4(476.0,7.0,5.5,1.28),Vector4(551.0,-7.0,6.0,1.23)]:
		y+=a.w*gaussian(x,a.x,a.z)*gaussian(z,a.y,3.8)
	# Subtle camber variation visible from the summit, no flat clone.
	var cross:=sin(x*.037+z*.38)*sin(x*.022-z*.16)*(.085+.23*side)
	return taper*(y+cross)

static func risk_rate(speed:float,filtered_spin:float,rough_load:float)->float:
	# Actual measured speed and axle angle rate, not location/score. The
	# comfortable band recovers slowly; overspeed builds genuine load.
	var spin:=maxf(0.0,filtered_spin-4.1)*.075
	var moderate:=pow(maxf(0.0,speed-5.0),2.0)*.12
	var overspeed:=pow(maxf(0.0,speed-10.0),2.0)*2.1
	var rough:=maxf(0.0,rough_load-1.6)*.023
	return spin+moderate+overspeed+rough-.035
