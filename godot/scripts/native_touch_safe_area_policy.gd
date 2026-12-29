extends RefCounted
## Held native iPad safe-area transform policy. Not wired to layout yet.
## Safe-area geometry and physical-point sizing are deliberately separate.
const MIN_TOUCH_POINTS:=44.0
const EPS:=0.000001

static func _valid_rect(rect:Rect2)->bool:
	return rect.position.is_finite() and rect.size.is_finite() and rect.size.x>0.0 and rect.size.y>0.0

static func _axis_aligned(transform:Transform2D)->bool:
	# The actual root Window stretch is positive axis-aligned. Reject a
	# rotated/sheared/reflected arbitrary mapping rather than bounding-box
	# expansion of a safe polygon that could admit unsafe pixels.
	return transform.x.is_finite() and transform.y.is_finite() and transform.origin.is_finite() and transform.x.x>EPS and transform.y.y>EPS and transform.x.y==0.0 and transform.y.x==0.0

static func _inward(rect:Rect2)->Rect2:
	var start:=rect.position.ceil()
	var end:=rect.end.floor()
	return Rect2(start,Vector2(maxf(0.,end.x-start.x),maxf(0.,end.y-start.y)))

static func _point_metrics(transform:Transform2D,pixels_per_point:float)->Dictionary:
	if not _axis_aligned(transform) or not is_finite(pixels_per_point) or pixels_per_point<=EPS:
		return {"valid":false,"point_per_logical":Vector2.ZERO,"minimum_logical":MIN_TOUCH_POINTS}
	var scale:=Vector2(transform.x.x,transform.y.y)/pixels_per_point
	var smaller:=minf(scale.x,scale.y)
	if not scale.is_finite() or smaller<=EPS:return {"valid":false,"point_per_logical":Vector2.ZERO,"minimum_logical":MIN_TOUCH_POINTS}
	return {"valid":true,"point_per_logical":scale,"minimum_logical":maxf(MIN_TOUCH_POINTS,ceilf(MIN_TOUCH_POINTS/smaller))}

static func _fallback(logical:Rect2,points:Dictionary,reason:String)->Dictionary:
	# Keep existing full logical layout usable if metadata is absent/invalid;
	# it is explicitly NOT a native safe-area or physical touch proof.
	var visible:=logical if _valid_rect(logical) else Rect2()
	return {"safe_valid":false,"actual_ios_api_queried":false,"reason":reason,"source":"fallback-unqualified","logical_visible":visible,"logical_safe":visible,"logical_safe_inward":_inward(visible),"safe_window_pixels":Rect2(),"point_metrics":points}

static func from_pixels(window_pixels:Rect2,display_safe_pixels:Rect2,logical_visible:Rect2,logical_to_window:Transform2D,pixels_per_point:float)->Dictionary:
	var points:=_point_metrics(logical_to_window,pixels_per_point)
	if not _valid_rect(logical_visible):return _fallback(logical_visible,points,"invalid logical viewport")
	if not _valid_rect(window_pixels):return _fallback(logical_visible,points,"invalid window pixels")
	if not _axis_aligned(logical_to_window):return _fallback(logical_visible,points,"unsupported viewport stretch transform")
	if not _valid_rect(display_safe_pixels):return _fallback(logical_visible,points,"display safe area absent or invalid")
	# DisplayServer API is absolute screen pixels; public root Window
	# get_screen_transform() is containing-window-local. Subtract origin once.
	var safe_global:=window_pixels.intersection(display_safe_pixels)
	if not _valid_rect(safe_global):return _fallback(logical_visible,points,"display safe area does not intersect window")
	var safe_window:=Rect2(safe_global.position-window_pixels.position,safe_global.size)
	var logical:=logical_to_window.affine_inverse()*safe_window
	logical=logical.intersection(logical_visible)
	if not _valid_rect(logical):return _fallback(logical_visible,points,"safe area outside logical viewport")
	var inward:=_inward(logical)
	if not _valid_rect(inward):return _fallback(logical_visible,points,"safe logical area too small after inward rounding")
	return {"safe_valid":true,"actual_ios_api_queried":false,"reason":"","source":"provided-pixel-geometry","logical_visible":logical_visible,"logical_safe":logical,"logical_safe_inward":inward,"safe_window_pixels":safe_window,"point_metrics":points}

static func for_ios_window(window:Window)->Dictionary:
	var visible:=window.get_visible_rect() if is_instance_valid(window) else Rect2()
	if not OS.has_feature("ios") or DisplayServer.get_name()=="headless":
		return _fallback(visible,_point_metrics(Transform2D(),0.),"not an actual native iOS window")
	if not is_instance_valid(window) or not window.is_inside_tree() or window!=window.get_tree().root:
		return _fallback(visible,_point_metrics(Transform2D(),0.),"requires actual root Window")
	var id:=window.get_window_id()
	var screen:=DisplayServer.window_get_current_screen(id)
	if screen<0:return _fallback(visible,_point_metrics(Transform2D(),0.),"actual screen not available")
	var window_rect:=Rect2(Vector2(DisplayServer.window_get_position(id)),Vector2(DisplayServer.window_get_size(id)))
	var display_safe:=Rect2(DisplayServer.get_display_safe_area(screen))
	var transform:=window.get_screen_transform()
	var scale:=DisplayServer.screen_get_scale(screen)
	var result:=from_pixels(window_rect,display_safe,visible,transform,scale)
	result["actual_ios_api_queried"]=true
	result["window_pixels"]=window_rect
	result["display_safe_pixels"]=display_safe
	result["logical_to_window"]=transform
	result["pixels_per_point"]=scale
	result["screen"]=screen
	if result.safe_valid:result["source"]="actual-ios-display-server"
	return result

static func clip_target(logical_target:Rect2,policy:Dictionary)->Dictionary:
	# Use actual control logical bounds already clipped against ancestor
	# containers, intersect safe layout independently of physical size.
	var clipped:=logical_target.intersection(policy.logical_safe_inward) if _valid_rect(logical_target) else Rect2()
	if not _valid_rect(clipped):clipped=Rect2()
	var points:Dictionary=policy.point_metrics
	var size_points:Variant=clipped.size*points.point_per_logical if points.valid else null
	var ok:bool=policy.safe_valid and points.valid and _valid_rect(clipped) and size_points.x>=MIN_TOUCH_POINTS and size_points.y>=MIN_TOUCH_POINTS
	return {"clipped_logical":clipped,"size_points":size_points,"qualifies_geometry":ok,"actual_ios_api_queried":bool(policy.get("actual_ios_api_queried",false))}
