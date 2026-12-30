class_name LegacyTabletSettingsLayout
extends RefCounted
## Geometry-only recovery for the explicit dedicated Web player when the
## player has disabled direct touch. Never owns events or changes Input.
const TARGET_CSS:=46.0 # 44px actual acceptance + 2px for fractional snapping
const BASE_MIN:=&"_tc_legacy_settings_original_minimum"
const BASE_POPUP_SEPARATION:=&"_tc_legacy_settings_original_popup_separation"

static var _startup_touch_points:=-1
static func requested_for(dedicated:bool,direct_touch_requested:bool,touch_capable:bool,explicit_negative:=false)->bool:
	return dedicated and not direct_touch_requested and touch_capable and not explicit_negative

static func actual_touch_points()->int:
	if not OS.has_feature("web"):return 0
	if _startup_touch_points<0:
		# Latch true native browser-reported capability, not a UA string,
		# mouse/trackpad activity, or a change to the user's preference.
		var points:Variant=JavaScriptBridge.eval("(()=>{const n=navigator.maxTouchPoints;return Number.isFinite(n)&&n>0?Math.floor(n):0;})()")
		_startup_touch_points=int(points) if (points is float or points is int) and is_finite(float(points)) and float(points)>0.0 else 0
	return _startup_touch_points

static func active()->bool:
	if not WebProfile.ipad_full_quality_active():return false
	return requested_for(true,ExperimentalFeatures.runtime_requested(&"touch_first_controls"),actual_touch_points()>0,"--no-legacy-tablet-settings-layout" in OS.get_cmdline_user_args())

## Actual CSS transform = root final transform followed by backing-to-CSS
## scale. Use the smaller singular value so a rotated or sheared transform
## cannot overestimate a control's shortest projected logical length.
static func from_geometry(transform:Transform2D,css:Vector2,backing:Vector2)->Dictionary:
	var invalid:Dictionary={"qualified":false,"minimum_logical":44.0,"css_per_logical":0.0}
	if not css.is_finite() or not backing.is_finite() or css.x<44.0 or css.y<44.0 or backing.x<=0.0 or backing.y<=0.0:return invalid
	var factor:=css/backing
	var x:=transform.x*factor
	var y:=transform.y*factor
	if not x.is_finite() or not y.is_finite():return invalid
	# Stable singular-value formula, avoiding cancellation when the two
	# projected axes are nearly equal (common on tablet DPR surfaces).
	var determinant:=absf(float(x.x)*float(y.y)-float(x.y)*float(y.x))
	var sum_diagonal:=float(x.x)+float(y.y)
	var diff_diagonal:=float(x.x)-float(y.y)
	var sum_off:=float(x.y)+float(y.x)
	var diff_off:=float(x.y)-float(y.x)
	var high:=0.5*(sqrt(sum_diagonal*sum_diagonal+diff_off*diff_off)+sqrt(diff_diagonal*diff_diagonal+sum_off*sum_off))
	if not is_finite(determinant) or determinant<=0.0 or not is_finite(high) or high<=0.0:return invalid
	var lower:=determinant/high
	if not is_finite(lower) or lower<=0.0:return invalid
	var minimum:=ceilf(TARGET_CSS/lower)
	if not is_finite(minimum) or minimum>2048.0:return invalid
	return {"qualified":true,"minimum_logical":maxf(44.0,minimum),"css_per_logical":lower}

static func actual(owner:Node)->Dictionary:
	if not active():return {"qualified":false,"minimum_logical":44.0,"css_per_logical":0.0}
	var raw:Variant=JavaScriptBridge.eval("(()=>{const c=document.getElementById('canvas')||document.querySelector('canvas');if(!c)return '';const r=c.getBoundingClientRect();return JSON.stringify({css:[r.width,r.height],backing:[c.width,c.height]});})()")
	if not raw is String or raw.is_empty():return {"qualified":false,"minimum_logical":44.0,"css_per_logical":0.0}
	var geometry:Variant=JSON.parse_string(raw)
	if not geometry is Dictionary or not geometry.get("css") is Array or not geometry.get("backing") is Array:return {"qualified":false,"minimum_logical":44.0,"css_per_logical":0.0}
	if geometry.css.size()!=2 or geometry.backing.size()!=2:return {"qualified":false,"minimum_logical":44.0,"css_per_logical":0.0}
	var root:Window=owner.get_tree().root
	return from_geometry(root.get_final_transform(),Vector2(float(geometry.css[0]),float(geometry.css[1])),Vector2(float(geometry.backing[0]),float(geometry.backing[1])))

## Only existing Settings controls are changed; original minima are kept
## so larger CSS surfaces restore their previous permissible sizes.
static func apply_control(control:Control,minimum:float)->void:
	if not (control is BaseButton or control is Slider) or not is_finite(minimum) or minimum<0.0:return
	if not control.has_meta(BASE_MIN):control.set_meta(BASE_MIN,control.custom_minimum_size)
	var original:Vector2=control.get_meta(BASE_MIN)
	var target:=Vector2(maxf(original.x,minimum),maxf(original.y,minimum))
	if control.custom_minimum_size!=target:control.custom_minimum_size=target
	if control is OptionButton:
		var popup:PopupMenu=(control as OptionButton).get_popup()
		if not popup.has_meta(BASE_POPUP_SEPARATION):popup.set_meta(BASE_POPUP_SEPARATION,popup.get_theme_constant("v_separation"))
		# Godot's actual popup hit rows include this vertical separation.
		# Preserve native popup/OptionButton signals; no replacement menu.
		var gap:=maxi(int(popup.get_meta(BASE_POPUP_SEPARATION)),ceili(minimum))
		if popup.get_theme_constant("v_separation")!=gap:popup.add_theme_constant_override("v_separation",gap)

static func apply_tree(node:Node,minimum:float)->void:
	if node is Control:apply_control(node,minimum)
	for child in node.get_children():apply_tree(child,minimum)
