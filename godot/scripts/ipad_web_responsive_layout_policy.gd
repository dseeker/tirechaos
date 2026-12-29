extends RefCounted
## Pure optional dedicated tablet landscape expansion decision.
## No runtime owner or viewport mutation; portrait-only policy remains exact.
const Portrait=preload("res://scripts/ipad_web_portrait_layout_policy.gd")
const POSITIVE:="--ipad-landscape-expand-review"
const NEGATIVE:="--no-ipad-landscape-expand-review"
const LEGACY:="legacy"
const PORTRAIT:="portrait_expand"
const LANDSCAPE:="landscape_expand"
const BAR_ROUNDING_TOLERANCE_PX:=1

static func landscape_requested(web:bool,full_quality:bool,touch_active:bool,args:PackedStringArray,query:int)->bool:
	return web and full_quality and touch_active and NEGATIVE not in args and query!=-1 and (POSITIVE in args or query==1)

static func _settings(mode:String)->Dictionary:
	match mode:
		PORTRAIT:return {"size":Portrait.BASE_PORTRAIT,"aspect":Window.CONTENT_SCALE_ASPECT_EXPAND}
		LANDSCAPE:return {"size":Portrait.BASE_LANDSCAPE,"aspect":Window.CONTENT_SCALE_ASPECT_EXPAND}
		LEGACY:return {"size":Portrait.BASE_LANDSCAPE,"aspect":Window.CONTENT_SCALE_ASPECT_KEEP}
	return {}

static func next_layout(sample:Dictionary,current:String,portrait_enabled:bool,landscape_enabled:bool)->Dictionary:
	var previous:=_settings(current)
	if previous.is_empty():return {"change":false,"layout":current,"reason":"unknown previous layout"}
	if not bool(sample.get("valid",false)):
		return {"change":false,"layout":current,"size":previous.size,"aspect":previous.aspect,"reason":sample.get("reason","invalid")}
	var desired:=LEGACY
	var portrait:bool=sample.get("portrait",false)
	if portrait and portrait_enabled:
		desired=PORTRAIT
	elif not portrait and landscape_enabled:
		var backing:Variant=sample.get("backing")
		if not backing is Array or backing.size()!=2 or not (backing[0] is int or backing[0] is float) or not (backing[1] is int or backing[1] is float):
			return {"change":false,"layout":current,"size":previous.size,"aspect":previous.aspect,"reason":"validated backing unavailable"}
		var width:=float(backing[0])
		var height:=float(backing[1])
		if not is_finite(width) or not is_finite(height) or width<=0.0 or height<=0.0 or width!=floorf(width) or height!=floorf(height):
			return {"change":false,"layout":current,"size":previous.size,"aspect":previous.aspect,"reason":"validated backing malformed"}
		# Narrower-than-16:9 tablet landscape only: retain exact original
		# logical width and expand vertical room. At true desktop 16:9 or
		# one backing pixel of rounding, previous KEEP contract is exact.
		# Wider ratios also retain legacy until separately reviewed.
		var keep_height:=roundi(width*9.0/16.0)
		if int(height)>keep_height+BAR_ROUNDING_TOLERANCE_PX:desired=LANDSCAPE
	var next:=_settings(desired)
	return {"change":desired!=current,"layout":desired,"size":next.size,"aspect":next.aspect,"reason":""}
