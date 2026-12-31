extends Node
## One ordinary-Web logical UI owner. Physical canvas/renderer/3D scale untouched.
## Only active with the already opted-in launch or Ring compact controls; modal
## menus and other scenes preserve the original root. No QA status dependency.
const CAREER_SCENE:="res://scenes/descent_next_gen.tscn"
const RING_SCENE:="res://scenes/ring_toss.tscn"
var _window:Window
var _baseline:=Vector2i.ZERO
var _owned_value:=Vector2i.ZERO
var _owns:=false
var _blocked:=false
var _ordinary_web:=false

func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	_window=get_tree().root
	_baseline=_window.content_scale_size
	if not OS.has_feature("web"):
		set_process(false);return
	# Dedicated touch/iPad shells have their own distinct viewport policy.
	var profile:String=String(JavaScriptBridge.eval("String(!!window.__tireChaosIpadFullQualityProfile || !!window.__tireChaosTouchProfileRequested)"))
	_ordinary_web=profile=="false"
	if not _ordinary_web or _baseline!=Vector2i(1600,900) or not _matches_original_policy():
		set_process(false);return

func _matches_original_policy()->bool:
	return is_instance_valid(_window) and _window.content_scale_mode==Window.CONTENT_SCALE_MODE_CANVAS_ITEMS and _window.content_scale_aspect==Window.CONTENT_SCALE_ASPECT_KEEP and is_equal_approx(_window.content_scale_factor,1.0)

func _eligible_scene()->bool:
	if get_tree().paused:return false
	var settings:=get_node_or_null("/root/PlayerSettings")
	if is_instance_valid(settings) and is_instance_valid(settings.panel) and settings.panel.visible:return false
	var nav:=get_node_or_null("/root/ModeNavigation")
	if is_instance_valid(nav) and (nav.menu_open or nav.pending_scene_change):return false
	var scene:=get_tree().current_scene
	if not is_instance_valid(scene):return false
	for key in ["mode_hub","career_panel","garage_panel","exploration_panel"]:
		if key in scene:
			var panel:Variant=scene.get(key)
			if is_instance_valid(panel) and panel is Control and panel.is_visible_in_tree():return false
	match scene.scene_file_path:
		CAREER_SCENE:
			return ExperimentalFeatures.runtime_requested(&"career_launch_instrument") or ExperimentalFeatures.runtime_requested(&"career_stock_compact_ready")
		RING_SCENE:
			return ExperimentalFeatures.runtime_requested(&"ring_compact_loft_hud")
	return false

func _target()->Vector2i:
	if not _eligible_scene():return _baseline
	var backing:=DisplayServer.window_get_size()
	var ratio:=DisplayServer.screen_get_scale()
	if not is_finite(ratio) or ratio<=0.0 or backing.x<=0 or backing.y<=0:return _baseline
	# Scope is ordinary same-aspect desktop Web only. Other aspect policies
	# remain stock, rather than silently changing the 3D camera framing.
	if absf(float(backing.x)/float(backing.y)-float(_baseline.x)/float(_baseline.y))>.001:return _baseline
	var logical:=Vector2i(roundi(float(backing.x)/ratio),roundi(float(backing.y)/ratio))
	if logical.x<720 or logical.y<400 or logical.x>=_baseline.x or logical.y>=_baseline.y:return _baseline
	return logical

func _restore()->void:
	if not _owns:return
	if is_instance_valid(_window) and _matches_original_policy() and _window.content_scale_size==_owned_value:
		_window.content_scale_size=_baseline
	else:
		# Never clobber a foreign owner. Future attempts fail closed.
		_blocked=true
	_owns=false
	_owned_value=Vector2i.ZERO

func suspend_now()->void:
	_restore()

func _process(_delta:float)->void:
	if not _ordinary_web or _blocked:return
	if not _matches_original_policy():
		_restore();_blocked=true;return
	if _owns and _window.content_scale_size!=_owned_value:
		_owns=false;_blocked=true;return
	var target:=_target()
	if target==_baseline:
		_restore();return
	if not _owns and _window.content_scale_size!=_baseline:
		_blocked=true;return
	if _owns and target==_owned_value:return
	_window.content_scale_size=target
	_owned_value=target
	_owns=true

func _exit_tree()->void:
	_restore()
