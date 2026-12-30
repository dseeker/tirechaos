class_name EverestCompactTouchLaunchPanel
extends EverestLaunchPanel
## Optional Everest-only presentation, using the original controls and signals.
## No native safe-area owner, world/profile/physics edits or input synthesis.
const ENABLE:="--everest-touch-compact-launch"
const DISABLE:="--no-everest-touch-compact-launch"
var compact_active:=false
var configuration_scroll:ScrollContainer
var fixed_actions:HBoxContainer
var column:VBoxContainer
var configuration:VBoxContainer
var original_line:HFlowContainer
var original_actions:HFlowContainer
var original_minima:Dictionary={}
var original_flags:Dictionary={}
var original_panel_skin:StyleBoxFlat
var launch_index:=0
var garage_index:=0
var current_floor:=-1.0
var last_view:=Vector2.ZERO
var original_garage_text:=""
var exploring_now:=false

static func enabled(owner:Node)->bool:
	var args:=OS.get_cmdline_user_args()
	return ENABLE in args and DISABLE not in args and ExperimentalFeatures.runtime_requested(&"touch_first_controls") and is_instance_valid(TouchFirstProfile.adapter(owner))

func _ready()->void:
	super._ready()
	original_line=launch_button.get_parent() as HFlowContainer
	original_actions=garage_button.get_parent() as HFlowContainer
	column=original_line.get_parent() as VBoxContainer
	original_panel_skin=get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	launch_index=launch_button.get_index()
	garage_index=garage_button.get_index()
	original_garage_text=garage_button.text
	for c in [tire_picker,power_slider,aim_slider,launch_button,garage_button,camera_button,reset_button]:
		original_minima[c.get_instance_id()]=c.custom_minimum_size
		original_flags[c.get_instance_id()]=c.size_flags_horizontal
	get_viewport().size_changed.connect(_queue_layout)
	_queue_layout()

func _queue_layout()->void:
	call_deferred("_layout")

func _minimum()->float:
	var adapter:Variant=TouchFirstProfile.adapter(self)
	return maxf(44.0,adapter.target_minimum()) if is_instance_valid(adapter) else 44.0

func _apply_target_floor(floor_value:float)->void:
	for item in [tire_picker,power_slider,aim_slider,launch_button,garage_button,camera_button,reset_button]:
		var c:=item as Control
		var base:Vector2=original_minima[c.get_instance_id()]
		c.custom_minimum_size=Vector2(maxf(base.x,floor_value),maxf(base.y,floor_value))

func _compact_build()->void:
	# All seven authoritative inputs are the original objects. Signals do
	# not reconnect; only the panel's presentation hierarchy is changed.
	var focus:=get_viewport().gui_get_focus_owner()
	configuration_scroll=ScrollContainer.new()
	configuration_scroll.name="EverestTouchConfiguration"
	configuration_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	configuration_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	configuration_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	configuration_scroll.follow_focus=true
	column.add_child(configuration_scroll)
	column.move_child(configuration_scroll,1)
	configuration=VBoxContainer.new()
	configuration.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	configuration.add_theme_constant_override("separation",5)
	configuration_scroll.add_child(configuration)
	original_line.reparent(configuration,false)
	original_actions.reparent(configuration,false)
	fixed_actions=HBoxContainer.new()
	fixed_actions.name="EverestTouchFixedActions"
	fixed_actions.add_theme_constant_override("separation",8)
	column.add_child(fixed_actions)
	launch_button.reparent(fixed_actions,false)
	garage_button.reparent(fixed_actions,false)
	launch_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	garage_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	# Keep the original decorated title and controls; only margins and
	# wrapping gaps shrink to leave room for a genuine scrolling body.
	var skin:=original_panel_skin.duplicate() as StyleBoxFlat
	skin.content_margin_left=12;skin.content_margin_right=12
	skin.content_margin_top=8;skin.content_margin_bottom=8
	add_theme_stylebox_override("panel",skin)
	column.add_theme_constant_override("separation",5)
	original_line.add_theme_constant_override("h_separation",10)
	original_line.add_theme_constant_override("v_separation",6)
	if is_instance_valid(focus) and is_ancestor_of(focus):focus.grab_focus()

func _restore_wide(floor_value:float)->void:
	var focus:=get_viewport().gui_get_focus_owner()
	launch_button.reparent(original_line,false);original_line.move_child(launch_button,launch_index)
	garage_button.reparent(original_actions,false);original_actions.move_child(garage_button,garage_index)
	original_line.reparent(column,false);column.move_child(original_line,1)
	original_actions.reparent(column,false);column.move_child(original_actions,2)
	column.remove_child(configuration_scroll);configuration_scroll.queue_free();configuration_scroll=null;configuration=null
	column.remove_child(fixed_actions);fixed_actions.queue_free();fixed_actions=null
	for item in [tire_picker,power_slider,aim_slider,launch_button,garage_button,camera_button,reset_button]:
		var c:=item as Control
		c.size_flags_horizontal=int(original_flags[c.get_instance_id()])
	_apply_target_floor(floor_value)
	add_theme_stylebox_override("panel",original_panel_skin)
	column.add_theme_constant_override("separation",8)
	original_line.add_theme_constant_override("h_separation",14)
	original_line.add_theme_constant_override("v_separation",10)
	if not exploring_now:garage_button.text=original_garage_text
	offset_left=20;offset_right=-20;offset_top=-184;offset_bottom=-14
	if is_instance_valid(focus) and is_ancestor_of(focus):focus.grab_focus()

func _layout()->void:
	if not is_inside_tree() or not is_instance_valid(original_line):return
	var view:=get_viewport().get_visible_rect().size
	var floor_value:=_minimum()
	var wanted:=enabled(self) and (view.x<1050.0 or view.y<560.0)
	if wanted==compact_active and view==last_view and is_equal_approx(floor_value,current_floor):return
	last_view=view;current_floor=floor_value
	if wanted!=compact_active:
		compact_active=wanted
		if compact_active:_compact_build()
		else:_restore_wide(floor_value)
	if not compact_active:return # initially wide stock is never normalized
	_apply_target_floor(floor_value)
	configuration_scroll.custom_minimum_size.y=maxf(52.0,floor_value)
	offset_left=12;offset_right=-12;offset_bottom=-12
	# Only the presentation dock grows on shorter screens. No viewport or
	# render scale change. If a larger true point minimum cannot fit, the
	# strict actual test must report clipped geometry, never waive the floor.
	offset_top=-minf(maxf(220.0,view.y*.54),view.y*.68)
	garage_button.text="MAP" if exploring_now else "RETURN TO CAREER"

func reflect(state:String,heading:float,power:float,range_mps:Vector2,tire_locked:bool,score:int,hits:int,shots:int,passed:bool)->void:
	super.reflect(state,heading,power,range_mps,tire_locked,score,hits,shots,passed)
	_layout()

func set_exploration_copy(value:bool,state:String)->void:
	exploring_now=value
	if not compact_active:return
	garage_button.text="MAP" if value else "RETURN TO CAREER"
	if value:
		tip.text="MAP PLACEMENT  ·  SET AIM / POWER  ·  TAP LAUNCH  ·  NO CAREER RECORD" if state=="READY" else "RETURN TO READY OR MAP  ·  NO CAREER RECORD"
