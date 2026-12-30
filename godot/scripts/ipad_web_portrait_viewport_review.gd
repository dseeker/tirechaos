extends Node
## Independently opted-in dedicated iPad Web touch-first viewport layouts.
## Only root content_scale_size/aspect on a verified responsive boundary.
## No root/window/canvas resize, render settings, save, scene or physics change.
const Policy=preload("res://scripts/ipad_web_portrait_layout_policy.gd")
const Responsive=preload("res://scripts/ipad_web_responsive_layout_policy.gd")
const SAMPLE_PERIOD_MS:=100

var _window:Window
var _enabled:=false
var _layout:=Responsive.LEGACY
var _portrait_enabled:=false
var _landscape_enabled:=false
var _sample_pending:=false
var _applying:=false
var _last_poll:=0
var _last_valid_sample:Dictionary={}
var _stable_sample:Dictionary={}
var _stable_since:=0
var _fault:=""
var _reason:=""
var _transitions:=0
var _initial_transitions:=0
var _live_cancellations:=0

static func _requests_now()->Dictionary:
	if not OS.has_feature("web") or not WebProfile.ipad_full_quality_active() or not ExperimentalFeatures.runtime_requested(&"touch_first_controls"):return {"portrait":false,"landscape":false}
	var portrait_query:Variant=JavaScriptBridge.eval("(()=>{const q=new URLSearchParams(location.search);return q.get('ipad-portrait')==='0'||q.get('no-ipad-portrait')==='1'?-1:(q.get('ipad-portrait')==='1'?1:0)})()")
	var landscape_query:Variant=JavaScriptBridge.eval("(()=>{const q=new URLSearchParams(location.search);return q.get('ipad-landscape')==='0'||q.get('no-ipad-landscape')==='1'?-1:(q.get('ipad-landscape')==='1'?1:0)})()")
	var args:=OS.get_cmdline_user_args()
	return {"portrait":Policy.requested(true,true,true,args,int(portrait_query) if portrait_query is float or portrait_query is int else 0),"landscape":Responsive.landscape_requested(true,true,true,args,int(landscape_query) if landscape_query is float or landscape_query is int else 0)}

static func requested_now()->bool:
	var requests:=_requests_now()
	return requests.portrait or requests.landscape

func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_process(false)

func configure(window:Window)->bool:
	if _enabled or not is_inside_tree():return false
	var requests:=_requests_now()
	if not requests.portrait and not requests.landscape:return false
	if not is_instance_valid(window) or not window.is_inside_tree() or window!=get_tree().root:return false
	if window.content_scale_mode!=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS or window.content_scale_aspect!=Window.CONTENT_SCALE_ASPECT_KEEP or window.content_scale_size!=Policy.BASE_LANDSCAPE:
		_fault="unexpected original root content scale"
		return false
	_window=window
	_portrait_enabled=requests.portrait
	_landscape_enabled=requests.landscape
	_enabled=true
	_window.size_changed.connect(_schedule_sample)
	# PlayerSettings calls this before its menu, before scene and navigation
	# creation. No live owner exists yet; if not truly startup, defer.
	if get_tree().current_scene==null and not is_instance_valid(get_node_or_null("/root/ModeNavigation")):
		var sample:=_read_actual_sample()
		_last_valid_sample=sample if sample.valid else {}
		if sample.valid:_apply(sample,true)
	set_process(true)
	_schedule_sample()
	return true

func _exit_tree()->void:
	_enabled=false
	if is_instance_valid(_window) and _window.size_changed.is_connected(_schedule_sample):_window.size_changed.disconnect(_schedule_sample)
	# Entire engine reload/session owns the original defaults. No viewport
	# write during teardown (there may no longer be a valid touch owner).

func _read_actual_sample()->Dictionary:
	if not _enabled or not is_instance_valid(_window):return {"valid":false,"reason":"inactive actual root"}
	var encoded:Variant=JavaScriptBridge.eval("(()=>{if(window.__tireChaosIpadFullQualityProfile!==true||typeof window.__tireChaosIpadViewportSnapshot!=='function')return '';return JSON.stringify(window.__tireChaosIpadViewportSnapshot())})()")
	if not encoded is String or encoded.is_empty():return {"valid":false,"reason":"dedicated actual canvas witness missing"}
	return Policy.validate_sample(JSON.parse_string(encoded),_window.size)

func _process(_delta:float)->void:
	if not _enabled or not _fault.is_empty():return
	var now:=Time.get_ticks_msec()
	if now-_last_poll>=SAMPLE_PERIOD_MS:
		_last_poll=now
		_schedule_sample()

func _schedule_sample()->void:
	if not _enabled or _applying or _sample_pending or not _fault.is_empty():return
	_sample_pending=true
	_stable_observation.call_deferred()

func _stable_observation()->void:
	_sample_pending=false
	if not _enabled or _applying or not _fault.is_empty():return
	var sample:=_read_actual_sample()
	if not sample.valid:
		_reason=sample.reason
		_stable_sample={}
		return
	_last_valid_sample=sample
	var next:=Responsive.next_layout(sample,_layout,_portrait_enabled,_landscape_enabled)
	if not next.change:
		_reason=""
		_stable_sample={}
		return
	# Avoid resize storms/temporary unsynchronized browser backing. Require
	# two identical actual observations separated by at least 100ms wall time.
	var now:=Time.get_ticks_msec()
	if sample!=_stable_sample:
		_stable_sample=sample
		_stable_since=now
		_reason="waiting for stable actual canvas"
		return
	if now-_stable_since<SAMPLE_PERIOD_MS:return
	# Do not remap a focused text editor as its keyboard resizes the page.
	var focused:=_window.gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit:
		_reason="text input focused; responsive transition deferred"
		return
	_apply(sample,false)
	_stable_sample={}

func _owned_root_contract()->bool:
	return is_instance_valid(_window) and _window.content_scale_mode==Window.CONTENT_SCALE_MODE_CANVAS_ITEMS and _window.content_scale_size==(Policy.BASE_PORTRAIT if _layout==Responsive.PORTRAIT else Policy.BASE_LANDSCAPE) and _window.content_scale_aspect==(Window.CONTENT_SCALE_ASPECT_KEEP if _layout==Responsive.LEGACY else Window.CONTENT_SCALE_ASPECT_EXPAND)

func can_cancel_for_layout()->bool:
	# Session-latched owner identity only; no input setter exposed to JS.
	return _enabled and _applying and _fault.is_empty()

func _apply(sample:Dictionary,startup:bool)->void:
	if not _owned_root_contract():
		_fault="external root content scale change; no override"
		return
	var next:=Responsive.next_layout(sample,_layout,_portrait_enabled,_landscape_enabled)
	if not next.change:return
	_applying=true
	if startup:
		if get_tree().current_scene!=null or is_instance_valid(get_node_or_null("/root/ModeNavigation")):
			_reason="startup boundary passed"
			_applying=false
			return
	else:
		var navigation:Variant=get_node_or_null("/root/ModeNavigation")
		var binder:Variant=navigation.touch_review if is_instance_valid(navigation) else null
		if not is_instance_valid(binder) or not binder.cancel_ipad_portrait_reflow(self):
			_reason="actual touch owner unavailable or refused cancellation"
			_applying=false
			return
		_live_cancellations+=1
	# Revalidate after cancellation; no writes if actual canvas/root changed
	# during boundary cleanup. Both setters execute synchronously with no
	# flush or await between them. Existing size_changed recalculates touch.
	if not _owned_root_contract() or _read_actual_sample()!=sample:
		_reason="actual canvas or root contract changed before application"
		_applying=false
		return
	var size_before:=_window.size
	var quality_before:=_window.scaling_3d_scale
	var renderer_before:=RenderingServer.get_current_rendering_method()
	_window.content_scale_aspect=next.aspect
	_window.content_scale_size=next.size
	_layout=next.layout
	_transitions+=1
	if startup:_initial_transitions+=1
	if not _owned_root_contract() or _window.size!=size_before or _window.scaling_3d_scale!=quality_before or RenderingServer.get_current_rendering_method()!=renderer_before:
		_fault="unexpected root backing or quality drift after layout; review blocked"
	_reason=""
	_applying=false

static func _v2(value:Vector2)->Array:
	return [value.x,value.y]

static func _xf(value:Transform2D)->Array:
	return [_v2(value.x),_v2(value.y),_v2(value.origin)]

func snapshot()->Dictionary:
	if not is_instance_valid(_window):return {"active":false,"fault":_fault}
	var visible:=_window.get_visible_rect()
	var mapped:=_window.get_screen_transform()*visible
	return {"active":_enabled,"portrait":_layout==Responsive.PORTRAIT,"layout":_layout,"portrait_enabled":_portrait_enabled,"landscape_enabled":_landscape_enabled,"fault":_fault,"reason":_reason,"transitions":_transitions,"initial_transitions":_initial_transitions,"live_cancellations":_live_cancellations,"actual_canvas_sample":_last_valid_sample.duplicate(true),"actual_root_size":_v2(Vector2(_window.size)),"logical_viewport":[_v2(visible.position),_v2(visible.size)],"mapped_root":[_v2(mapped.position),_v2(mapped.size)],"screen_transform":_xf(_window.get_screen_transform()),"stretch_transform":_xf(_window.get_stretch_transform()),"final_transform":_xf(_window.get_final_transform()),"content_scale_size":_v2(Vector2(_window.content_scale_size)),"content_scale_mode":int(_window.content_scale_mode),"content_scale_aspect":int(_window.content_scale_aspect),"actual_quality_scale":_window.scaling_3d_scale,"actual_renderer":RenderingServer.get_current_rendering_method()}
