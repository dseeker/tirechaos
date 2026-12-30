extends Node
## Native safe-area review owner. One gated instance in existing navigation.
## One explicit full-rect UI interior, direct identity CanvasLayer, or a
## narrowly verified full-screen STOP backdrop / explicit IGNORE outer root.
## Pure planning is usable independently; native activation requires actual iOS and explicit opt-in.
const SafePolicy=preload("res://scripts/native_touch_safe_area_policy.gd")
const SAMPLE_PERIOD:=0.25
const POSITIVE:="--native-touch-safe-area-review"
const NEGATIVE:="--no-native-touch-safe-area-review"

var _window_ref:WeakRef
var _root_ref:WeakRef
var _backdrop_ref:WeakRef
var _outer_ref:WeakRef
var _minimum_required:Callable
var _prepare_before_fit:Callable
var _cancel_before_layout:Callable
var _baseline:=Vector4.ZERO
var _applied:=Vector4.ZERO
var _last_fingerprint:Dictionary={}
var _last_policy:Dictionary={}
var _pending:=false
var _generation:=0
var _elapsed:=0.0
var _active:=false
var _stopping:=false
var _writes:=0
var _fault:=""

static func requested(args:PackedStringArray,ios:bool,touch_active:bool,headless:bool)->bool:
	return ios and touch_active and not headless and POSITIVE in args and not NEGATIVE in args

static func fingerprint(policy:Dictionary)->Dictionary:
	# All dimensions are real source from the policy. Rect changes with the
	# same logical viewport size cannot be missed. Never key by size alone.
	var result:Dictionary={}
	for k in ["safe_valid","actual_ios_api_queried","reason","screen","window_pixels","display_safe_pixels","logical_to_window","pixels_per_point","logical_visible","logical_safe_inward","point_metrics"]:
		result[k]=policy.get(k,null)
	return result

static func plan(policy:Dictionary,baseline:Vector4,last:Dictionary,already_applied:Vector4)->Dictionary:
	var next:=fingerprint(policy)
	var current:=baseline
	var visible:Rect2=policy.logical_visible
	var safe:Rect2=policy.logical_safe_inward
	# Offsets relative to the existing full-rect anchors. A fallback is
	# exactly original offsets, not a fictional physical-safe rectangle.
	if policy.safe_valid:
		current+=Vector4(safe.position.x-visible.position.x,safe.position.y-visible.position.y,safe.end.x-visible.end.x,safe.end.y-visible.end.y)
	var geometry_changed:=current!=already_applied
	return {"fingerprint":next,"fingerprint_changed":next!=last,"geometry_changed":geometry_changed,"offsets":current,"requires_cancel":geometry_changed or (not last.is_empty() and next!=last),"qualifies_actual":bool(policy.safe_valid) and bool(policy.actual_ios_api_queried) and bool(policy.point_metrics.valid)}

static func _offsets(control:Control)->Vector4:
	return Vector4(control.offset_left,control.offset_top,control.offset_right,control.offset_bottom)

static func _full_anchor(control:Control)->bool:
	return control.anchor_left==0.0 and control.anchor_top==0.0 and control.anchor_right==1.0 and control.anchor_bottom==1.0

static func _explicit_full_rect(window:Window,control:Control,filter:int)->bool:
	return is_instance_valid(control) and control.is_inside_tree() and control.get_viewport()==window and _full_anchor(control) and _offsets(control)==Vector4.ZERO and control.get_global_rect()==window.get_visible_rect() and control.get_global_transform()==Transform2D(0.0,window.get_visible_rect().position) and control.mouse_filter==filter

static func eligible_layout(window:Window,control:Control,backdrop:ColorRect=null,outer:Control=null)->bool:
	if not is_instance_valid(window) or not is_instance_valid(control) or not control.is_inside_tree() or control.get_viewport()!=window:return false
	if not window.is_inside_tree() or window!=window.get_tree().root or not _full_anchor(control):return false
	var layer:CanvasLayer
	if outer!=null:
		if control.rotation!=0.0 or control.scale!=Vector2.ONE or control.pivot_offset!=Vector2.ZERO:return false
		# Exactly one explicitly supplied full-rect IGNORE ancestor, never
		# recursive discovery or an already-inset/rendering parent.
		if not _explicit_full_rect(window,outer,Control.MOUSE_FILTER_IGNORE):return false
		layer=outer.get_parent() as CanvasLayer
		if backdrop!=null:
			if not _explicit_full_rect(window,backdrop,Control.MOUSE_FILTER_STOP) or backdrop.get_parent()!=outer or control.get_parent()!=backdrop:return false
		else:
			if control.get_parent()!=outer or control.mouse_filter!=Control.MOUSE_FILTER_IGNORE:return false
	elif backdrop!=null:
		if not is_instance_valid(backdrop) or not backdrop.is_inside_tree() or control.get_parent()!=backdrop:return false
		if not _full_anchor(backdrop) or _offsets(backdrop)!=Vector4.ZERO or backdrop.get_global_rect()!=window.get_visible_rect():return false
		if backdrop.get_global_transform()!=Transform2D(0.0,window.get_visible_rect().position) or backdrop.mouse_filter!=Control.MOUSE_FILTER_STOP:return false
		layer=backdrop.get_parent() as CanvasLayer
	else:layer=control.get_parent() as CanvasLayer
	if not is_instance_valid(layer) or layer.transform!=Transform2D.IDENTITY or layer.follow_viewport_enabled:return false
	return true

static func prospective_extent(policy:Dictionary,offsets:Vector4)->Vector2:
	var visible:Rect2=policy.logical_visible
	return visible.size+Vector2(offsets.z-offsets.x,offsets.w-offsets.y)

static func fits_minimum(policy:Dictionary,offsets:Vector4,minimum:Vector2)->bool:
	var available:=prospective_extent(policy,offsets)
	return available.x>=minimum.x and available.y>=minimum.y

func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_process(_active)

func register_native_root(window:Window,content:Control,touch_active:bool,cancel_before_layout:Callable,backdrop:ColorRect=null,outer:Control=null,minimum_required:Callable=Callable(),prepare_before_fit:Callable=Callable())->bool:
	# Explicit native review only; negative wins, ordinary/Web/headless no-op.
	# Owner must accept the existing actual ownership cancellation callable.
	if _active or _stopping or not _fault.is_empty() or not is_inside_tree() or not requested(OS.get_cmdline_user_args(),OS.has_feature("ios"),touch_active,DisplayServer.get_name()=="headless"):return false
	if not eligible_layout(window,content,backdrop,outer) or not cancel_before_layout.is_valid():return false
	if prepare_before_fit.is_valid():
		# This extra presentation step belongs only to the exact Garage backdrop.
		if not is_instance_valid(backdrop) or prepare_before_fit.get_object()!=backdrop or prepare_before_fit.get_method()!=&"native_short_prepare_before_fit":return false
		var script:Script=backdrop.get_script() as Script
		if not is_instance_valid(script) or script.resource_path!="res://scripts/career_garage.gd":return false
	_window_ref=weakref(window)
	_root_ref=weakref(content)
	_backdrop_ref=weakref(backdrop) if backdrop!=null else null
	_outer_ref=weakref(outer) if outer!=null else null
	_minimum_required=minimum_required
	_prepare_before_fit=prepare_before_fit
	_cancel_before_layout=cancel_before_layout
	_baseline=_offsets(content)
	_applied=_baseline
	_last_fingerprint={}
	_last_policy={}
	_fault=""
	_active=true
	_generation+=1
	_elapsed=0.0
	window.size_changed.connect(request_sample)
	content.tree_exiting.connect(_content_exiting,CONNECT_ONE_SHOT)
	set_process(true)
	request_sample()
	return true

func request_sample()->void:
	if not _active or _pending:return
	_pending=true
	_sample_deferred.call_deferred(_generation)

func _process(delta:float)->void:
	if not _active:return
	_elapsed+=maxf(0.0,delta)
	if _elapsed>=SAMPLE_PERIOD:
		_elapsed=0.0
		request_sample()

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_WINDOW_FOCUS_IN or what==NOTIFICATION_APPLICATION_RESUMED:
		request_sample()

func _content()->Control:
	return _root_ref.get_ref() as Control if _root_ref!=null else null

func _window()->Window:
	return _window_ref.get_ref() as Window if _window_ref!=null else null

func _backdrop()->ColorRect:
	return _backdrop_ref.get_ref() as ColorRect if _backdrop_ref!=null else null

func _outer()->Control:
	return _outer_ref.get_ref() as Control if _outer_ref!=null else null

func _minimum(control:Control)->Vector2:
	var minimum:=control.get_combined_minimum_size()
	if _minimum_required.is_valid():
		var requested_minimum:Variant=_minimum_required.call()
		if not requested_minimum is Vector2 or not requested_minimum.is_finite() or requested_minimum.x<0.0 or requested_minimum.y<0.0:return Vector2(INF,INF)
		minimum=Vector2(maxf(minimum.x,requested_minimum.x),maxf(minimum.y,requested_minimum.y))
	return minimum

func _sample_deferred(generation:int)->void:
	if generation!=_generation:return
	_pending=false
	if not _active:return
	var control:=_content()
	var window:=_window()
	if (_backdrop_ref!=null and not is_instance_valid(_backdrop())) or (_outer_ref!=null and not is_instance_valid(_outer())) or not eligible_layout(window,control,_backdrop(),_outer()) or not _cancel_before_layout.is_valid():
		_fault="lost explicit owner or changed layout contract"
		_stop(false)
		return
	if _offsets(control)!=_applied:
		_fault="external offset change; refuses to overwrite new owner layout"
		_stop(false)
		return
	var actual:=SafePolicy.for_ios_window(window)
	var next:=plan(actual,_baseline,_last_fingerprint,_applied)
	if not next.fingerprint_changed:return
	var prepared:=false
	if _prepare_before_fit.is_valid():
		# Optional exact native Garage presentation pre-fit only. Existing
		# authoritative cancellation comes first; prepare must not write offsets.
		if _cancel_before_layout.call()!=true:
			_fault="actual ownership cancellation was refused before preparation"
			_stop(false)
			return
		control=_content();window=_window()
		if not _active:return
		if (_backdrop_ref!=null and not is_instance_valid(_backdrop())) or (_outer_ref!=null and not is_instance_valid(_outer())) or not eligible_layout(window,control,_backdrop(),_outer()) or _offsets(control)!=_applied:
			_fault="owner changed before native preparation"
			_stop(false)
			return
		if _prepare_before_fit.call(actual,next)!=true:
			_fault="native preparation refused"
			_stop(true)
			return
		control=_content();window=_window()
		if not _active:return
		if (_backdrop_ref!=null and not is_instance_valid(_backdrop())) or (_outer_ref!=null and not is_instance_valid(_outer())) or not eligible_layout(window,control,_backdrop(),_outer()) or _offsets(control)!=_applied:
			_fault="native preparation changed owner or offsets"
			_stop(false)
			return
		prepared=true
	if (next.geometry_changed or prepared) and not fits_minimum(actual,next.offsets,_minimum(control)):
		_fault="content minimum exceeds available safe extent"
		_stop(true)
		return
	if next.requires_cancel and not prepared:
		# This is review-only until an existing owner-bound cancellation
		# callback is independently accepted. No synthetic release or launch.
		if _cancel_before_layout.call()!=true:
			_fault="actual ownership cancellation was refused"
			_stop(false)
			return
		control=_content()
		window=_window()
		if not _active:return
		if (_backdrop_ref!=null and not is_instance_valid(_backdrop())) or (_outer_ref!=null and not is_instance_valid(_outer())) or not eligible_layout(window,control,_backdrop(),_outer()) or _offsets(control)!=_applied:
			_fault="owner changed after cancellation"
			_stop(false)
			return
	if next.geometry_changed:
		# Revalidate after the actual callback in case it changed minima.
		if not fits_minimum(actual,next.offsets,_minimum(control)):
			_fault="minimum changed during ownership cancellation"
			_stop(true)
			return
		_write_offsets(control,next.offsets)
	_last_policy=actual
	_last_fingerprint=next.fingerprint

func _write_offsets(control:Control,offsets:Vector4)->void:
	control.offset_left=offsets.x
	control.offset_top=offsets.y
	control.offset_right=offsets.z
	control.offset_bottom=offsets.w
	_applied=_offsets(control)
	_writes+=1
	# Container minimum sizes that force different offsets invalidate this
	# explicit anchor contract. Do not silently restore/clip or claim success.
	if _applied!=offsets:
		_fault="content minimum exceeds requested offsets"
		_stop(false)

func unregister_native_root()->void:
	_stop(true)

func abandon_native_scene_root(scene:Node,content:Control)->void:
	# Called only by the explicit real scene's _exit_tree. Dying scene
	# controls are never restored/reused; persistent modal owners do not use
	# this path.
	if _active and is_instance_valid(scene) and is_instance_valid(content) and content==_content() and scene.is_ancestor_of(content):_stop(false)

func _content_exiting()->void:
	_stop(false)

func _exit_tree()->void:
	_stop(true)

func _stop(restore:bool)->void:
	if not _active:return
	var content:=_content()
	var window:=_window()
	_active=false
	_generation+=1
	_stopping=true
	_pending=false
	set_process(false)
	if is_instance_valid(window) and window.size_changed.is_connected(request_sample):window.size_changed.disconnect(request_sample)
	if is_instance_valid(content) and content.tree_exiting.is_connected(_content_exiting):content.tree_exiting.disconnect(_content_exiting)
	if restore and is_instance_valid(content) and _offsets(content)==_applied and _applied!=_baseline and _cancel_before_layout.is_valid():
		var canceled:bool=_cancel_before_layout.call()==true
		if canceled and is_instance_valid(content) and content.is_inside_tree() and _offsets(content)==_applied:_write_offsets(content,_baseline)
		elif is_instance_valid(content):_fault="restoration refused; further registration disabled"
	_root_ref=null
	_backdrop_ref=null
	_outer_ref=null
	_minimum_required=Callable()
	_prepare_before_fit=Callable()
	_window_ref=null
	_cancel_before_layout=Callable()
	_stopping=false

func snapshot()->Dictionary:
	return {"active":_active,"fault":_fault,"writes":_writes,"baseline":_baseline,"actual_offsets":_applied,"fingerprint":_last_fingerprint.duplicate(true),"policy":_last_policy.duplicate(true),"qualifies_actual":_active and _fault.is_empty() and not _last_policy.is_empty() and bool(_last_policy.safe_valid) and bool(_last_policy.actual_ios_api_queried) and bool(_last_policy.point_metrics.valid)}
