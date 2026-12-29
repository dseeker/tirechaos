class_name TouchFirstProfile
extends RefCounted
## Only explicit product/profile selection changes the absent preference.
## No user-agent detection; an existing saved OFF is authoritative.
static func default_requested()->bool:
	if OS.has_feature("tc_touch_first"):return true
	if not OS.has_feature("web"):return false
	return bool(JavaScriptBridge.eval("window.__tireChaosTouchProfileRequested === true || new URLSearchParams(location.search).get('touch-controls') === '1'"))

static func world_blocked(owner:Node)->bool:
	var navigation:Variant=owner.get_node_or_null("/root/ModeNavigation")
	if not is_instance_valid(navigation):return true
	return not is_instance_valid(navigation.touch_review) or navigation.touch_review.world_blocked(owner)

static func adapter(owner:Node)->Variant:
	var navigation:Variant=owner.get_node_or_null("/root/ModeNavigation")
	return navigation.touch_review if is_instance_valid(navigation) else null

static func claim_custom(owner:Control,index:int,local:Vector2)->bool:
	var review:Variant=adapter(owner)
	return is_instance_valid(review) and review.claim_custom(owner,index,local)

static func claim_world(owner:Node,index:int)->bool:
	var review:Variant=adapter(owner)
	return is_instance_valid(review) and review.claim_world(owner,index)

static func release_world(owner:Node,index:int)->void:
	var review:Variant=adapter(owner)
	if is_instance_valid(review):review.release_world(owner,index)

## Logical size required for a 44pt/CSSpx touch target; no renderer scaling.
## Headless only establishes a 44-logical-unit preliminary floor.
static func target_metrics(owner:Node)->Dictionary:
	var logical:Vector2=owner.get_viewport().get_visible_rect().size
	var scale:=1.0
	var source:="logical-only"
	if logical.x>0.0 and logical.y>0.0:
		if OS.has_feature("web"):
			var result:Variant=JavaScriptBridge.eval("(()=>{const c=document.getElementById('canvas')||document.querySelector('canvas');if(!c)return 0;const r=c.getBoundingClientRect();return Math.min(r.width/%s,r.height/%s)})()" %[str(logical.x),str(logical.y)])
			if (result is float or result is int) and is_finite(float(result)) and float(result)>0.0:
				scale=float(result)
				source="canvas-css-rect"
		elif OS.has_feature("ios"):
			var dpi:float=DisplayServer.screen_get_scale(DisplayServer.SCREEN_OF_MAIN_WINDOW)
			var pixels:Vector2=Vector2(DisplayServer.window_get_size())
			if dpi>0.0 and pixels.x>0.0 and pixels.y>0.0:
				scale=minf(pixels.x/logical.x,pixels.y/logical.y)/dpi
				source="native-window-points"
	return {"logical_size":logical,"point_per_logical":scale,"source":source,"minimum_logical":maxf(44.0,ceilf(44.0/maxf(0.01,scale)))}

## This entry is available only in the already opted-in touch session.
## Explicit negative hides it; the code itself never enables a saved feature.
static func developer_entry_requested()->bool:
	return ExperimentalFeatures.runtime_requested(&"touch_first_controls") and "--no-touch-developer-code-entry" not in OS.get_cmdline_user_args()
