extends RefCounted
## Pure dedicated portrait-review gate and real canvas sample validation.
## Does not configure a viewport, query a browser, write preferences or touch input.
const BASE_LANDSCAPE:=Vector2i(1600,900)
const BASE_PORTRAIT:=Vector2i(960,1280)
const POSITIVE:="--ipad-portrait-expand-review"
const NEGATIVE:="--no-ipad-portrait-expand-review"

static func requested(web:bool,full_quality:bool,touch_active:bool,args:PackedStringArray,query:int)->bool:
	return web and full_quality and touch_active and NEGATIVE not in args and query!=-1 and (POSITIVE in args or query==1)

static func _finite_number(value:Variant)->bool:
	return (value is float or value is int) and is_finite(float(value))

static func validate_sample(raw:Variant,root_backing:Vector2i)->Dictionary:
	# Observed actual safe CSS canvas and backing dimensions; fail rather
	# than infer from viewport aspect or force a new backing size.
	if not raw is Dictionary:return {"valid":false,"reason":"canvas snapshot missing"}
	var css:Variant=raw.get("css_rect")
	var backing:Variant=raw.get("backing")
	var dpr:Variant=raw.get("dpr")
	if not css is Array or css.size()!=4 or not backing is Array or backing.size()!=2 or not _finite_number(dpr) or float(dpr)<=0.0:return {"valid":false,"reason":"invalid canvas snapshot"}
	for n in css:
		if not _finite_number(n):return {"valid":false,"reason":"invalid CSS rect"}
	for n in backing:
		if not _finite_number(n) or float(n)!=floorf(float(n)) or float(n)<=0.0:return {"valid":false,"reason":"invalid backing dimensions"}
	var width:=float(css[2])
	var height:=float(css[3])
	if width<=0.0 or height<=0.0:return {"valid":false,"reason":"canvas hidden"}
	var real_backing:=Vector2i(int(backing[0]),int(backing[1]))
	var expected:=Vector2i(maxi(1,roundi(width*float(dpr))),maxi(1,roundi(height*float(dpr))))
	if real_backing!=expected:return {"valid":false,"reason":"CSS and actual DPR backing not synchronized"}
	if root_backing!=real_backing:return {"valid":false,"reason":"actual engine root backing not synchronized"}
	if raw.get("automatic_downscale",true)!=false:return {"valid":false,"reason":"full backing policy absent"}
	return {"valid":true,"reason":"","portrait":height>width,"css_rect":css.duplicate(),"backing":backing.duplicate(),"dpr":float(dpr)}

static func next_layout(sample:Dictionary,already_portrait:bool)->Dictionary:
	if not bool(sample.get("valid",false)):return {"change":false,"portrait":already_portrait,"reason":sample.get("reason","invalid")}
	var desired:bool=sample.portrait
	return {"change":desired!=already_portrait,"portrait":desired,"size":BASE_PORTRAIT if desired else BASE_LANDSCAPE,"aspect":Window.CONTENT_SCALE_ASPECT_EXPAND if desired else Window.CONTENT_SCALE_ASPECT_KEEP,"reason":""}
