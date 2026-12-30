class_name SwissCareerTouchLaunchPanel
extends PanelContainer
## Active direct-touch Career only. Presentation and genuine intent signals;
## the geographic stage alone owns release eligibility, state, score and body.
signal requested_release(index:int)
signal requested_tire(id:String)
signal requested_heading(value:float)
signal requested_power(value:float)
signal primary_pressed
signal return_pressed

var ridge_picker:OptionButton
var tire_picker:OptionButton
var aim_slider:HSlider
var power_slider:HSlider
var launch_button:Button
var return_button:Button
var configuration_scroll:ScrollContainer
var title_label:Label
var status_label:Label
var power_label:Label
var aim_label:Label
var syncing:=false
var last_viewport:=Vector2.ZERO
var last_target:=-1.0
var native_safe_parent:Control
const GOLD=Color("#e9b86c")
const LIGHT=Color("#f0f7ff")
const MUTED=Color("#aebfd0")

func _ready()->void:
	name="SwissCareerTouchLaunchPanel"
	mouse_filter=Control.MOUSE_FILTER_STOP
	grow_vertical=Control.GROW_DIRECTION_BEGIN
	var skin:=StyleBoxFlat.new()
	skin.bg_color=Color("#101b27f2");skin.border_color=Color("#8da8be")
	skin.set_border_width_all(1);skin.set_corner_radius_all(10)
	skin.content_margin_left=12;skin.content_margin_right=12
	skin.content_margin_top=8;skin.content_margin_bottom=8
	add_theme_stylebox_override("panel",skin)
	var col:=VBoxContainer.new()
	col.add_theme_constant_override("separation",6)
	add_child(col)
	var header:=HBoxContainer.new()
	header.add_theme_constant_override("separation",12)
	col.add_child(header)
	title_label=_label("05  /  SWISS ALPS",23,GOLD)
	title_label.add_theme_font_override("font",preload("res://assets/fonts/BebasNeue-Regular.ttf"))
	header.add_child(title_label)
	status_label=_label("",15,LIGHT)
	status_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	status_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	status_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	header.add_child(status_label)
	configuration_scroll=ScrollContainer.new()
	configuration_scroll.name="SwissTouchLaunchConfiguration"
	configuration_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	configuration_scroll.follow_focus=true
	configuration_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	configuration_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	col.add_child(configuration_scroll)
	var fields:=HFlowContainer.new()
	fields.name="SwissTouchLaunchFields"
	fields.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	fields.add_theme_constant_override("h_separation",10)
	fields.add_theme_constant_override("v_separation",8)
	configuration_scroll.add_child(fields)
	var ridge_col:=_field(fields,160)
	ridge_col.add_child(_label("RIDGE SEAT",14,MUTED))
	ridge_picker=_picker("SwissTouchRidgePicker",160)
	ridge_picker.item_selected.connect(func(index:int):
		if not syncing:requested_release.emit(index))
	ridge_col.add_child(ridge_picker)
	var tire_col:=_field(fields,146)
	tire_col.add_child(_label("EARNED TIRE",14,MUTED))
	tire_picker=_picker("SwissTouchTirePicker",146)
	tire_picker.item_selected.connect(func(index:int):
		if not syncing:requested_tire.emit(str(tire_picker.get_item_metadata(index))))
	tire_col.add_child(tire_picker)
	var aim_col:=_field(fields,158)
	aim_label=_label("DIRECTION",14,GOLD)
	aim_col.add_child(aim_label)
	aim_slider=_slider("SwissTouchAim",0.0,359.0,1.0,90.0)
	aim_slider.value_changed.connect(func(value:float):
		if not syncing:requested_heading.emit(value))
	aim_col.add_child(aim_slider)
	var power_col:=_field(fields,158)
	power_label=_label("RELEASE SPEED",14,GOLD)
	power_col.add_child(power_label)
	power_slider=_slider("SwissTouchPower",0.0,14.0,.1,10.0)
	power_slider.value_changed.connect(func(value:float):
		if not syncing:requested_power.emit(value))
	power_col.add_child(power_slider)
	var hint:=_label("Choose a ridge and heading. Terrain decides the route. Camera and reset remain in TOUCH ACTIONS.",14,MUTED)
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	hint.custom_minimum_size.x=150.0
	fields.add_child(hint)
	# Fixed original-intent actions: never lost when the configuration
	# wraps or scrolls, and never an automatically solved launch.
	var footer:=HBoxContainer.new()
	footer.name="SwissTouchFixedActions"
	footer.add_theme_constant_override("separation",8)
	col.add_child(footer)
	launch_button=_button("LAUNCH  ▶",true)
	launch_button.name="SwissTouchLaunch"
	launch_button.pressed.connect(func():primary_pressed.emit())
	footer.add_child(launch_button)
	return_button=_button("RETURN TO CAREER",false)
	return_button.name="SwissTouchReturn"
	return_button.pressed.connect(func():return_pressed.emit())
	footer.add_child(return_button)
	get_viewport().size_changed.connect(layout_for_viewport)

func _label(text:String,font_size:int,tint:Color)->Label:
	var label:=Label.new()
	label.text=text
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",tint)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return label

func _field(parent:HFlowContainer,width:float)->VBoxContainer:
	var col:=VBoxContainer.new()
	col.custom_minimum_size.x=width
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation",3)
	parent.add_child(col)
	return col

func _picker(node_name:String,width:float)->OptionButton:
	var option:=OptionButton.new()
	option.name=node_name
	option.fit_to_longest_item=false
	option.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	option.custom_minimum_size=Vector2(width,44)
	option.add_theme_font_size_override("font_size",16)
	return option

func _slider(node_name:String,minimum:float,maximum:float,increment:float,initial:float)->HSlider:
	var slider:=HSlider.new()
	slider.name=node_name
	slider.min_value=minimum;slider.max_value=maximum;slider.step=increment
	slider.value=initial;slider.custom_minimum_size=Vector2(140,44)
	var background:=StyleBoxFlat.new();background.bg_color=Color("#354a5b")
	background.set_corner_radius_all(4);background.content_margin_top=6;background.content_margin_bottom=6
	var fill:=background.duplicate() as StyleBoxFlat;fill.bg_color=GOLD
	slider.add_theme_stylebox_override("slider",background)
	slider.add_theme_stylebox_override("grabber_area",fill)
	slider.add_theme_stylebox_override("grabber_area_highlight",fill)
	return slider

func _button(text:String,primary:bool)->Button:
	var button:=Button.new()
	button.text=text;button.custom_minimum_size=Vector2(120,50 if primary else 44)
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size",20 if primary else 16)
	for kind in ["normal","hover","pressed","disabled"]:
		var bs:=StyleBoxFlat.new()
		if primary:bs.bg_color=Color("#ff793e") if kind=="normal" else Color("#ffb061") if kind=="hover" else Color("#de642d") if kind=="pressed" else Color("#42515c")
		else:bs.bg_color=Color("#33495a") if kind=="hover" else Color("#233544")
		bs.set_corner_radius_all(6);bs.set_border_width_all(1);bs.border_color=Color("#607e92")
		button.add_theme_stylebox_override(kind,bs)
	if primary:
		for item in ["font_color","font_hover_color","font_pressed_color"]:button.add_theme_color_override(item,Color("#111c26"))
		button.add_theme_color_override("font_disabled_color",Color("#b7c8d6"))
	return button

func set_native_safe_parent(interior:Control)->bool:
	# Actual opt-in iOS only; no headless/platform override or alternate owner.
	if not OS.has_feature("ios") or DisplayServer.get_name()=="headless" or not is_instance_valid(interior) or get_parent()!=interior or interior.name!="NativeSwissLaunchSafeInterior" or not is_instance_valid(interior.get_parent()) or interior.get_parent().name!="NativeSwissFullHUDRoot":return false
	var nav:Variant=get_node_or_null("/root/ModeNavigation")
	if not is_instance_valid(nav) or not nav.native_safe_review_requested():return false
	if is_instance_valid(native_safe_parent):return native_safe_parent==interior
	native_safe_parent=interior
	interior.resized.connect(layout_for_viewport)
	return true

func _target_minimum()->float:
	var target:=44.0
	var nav:Variant=get_node_or_null("/root/ModeNavigation")
	if is_instance_valid(nav) and is_instance_valid(nav.touch_review):target=maxf(44.0,nav.touch_review.target_minimum())
	return target

func _native_panel_minimum(target:float)->Vector2:
	# Read the actual fixed actions and scroll minimum, not nominal screen size.
	var panel_min:=get_combined_minimum_size()
	if not is_instance_valid(configuration_scroll) or not is_instance_valid(launch_button) or not is_instance_valid(return_button):return Vector2(INF,INF)
	var scroll_min:=configuration_scroll.get_combined_minimum_size()
	var launch_min:=launch_button.get_combined_minimum_size()
	var return_min:=return_button.get_combined_minimum_size()
	var footer_width:=maxf(target,launch_min.x)+maxf(target,return_min.x)+8.0+24.0
	var footer_extra:=maxf(0.0,target-maxf(launch_min.y,return_min.y))
	return Vector2(maxf(panel_min.x,footer_width),panel_min.y+maxf(0.0,target-scroll_min.y)+footer_extra)

func native_safe_minimum()->Vector2:
	var target:=_target_minimum()
	var panel_min:=_native_panel_minimum(target)
	return Vector2(panel_min.x+28.0,panel_min.y+maxf(120.0,target*2.0+32.0)+12.0)

func layout_for_viewport()->void:
	if not is_inside_tree():return
	var viewport:=get_viewport().get_visible_rect().size
	var native_layout:=is_instance_valid(native_safe_parent) and get_parent()==native_safe_parent
	if native_layout:
		viewport=native_safe_parent.size
		if not viewport.is_finite() or viewport.x<=0.0 or viewport.y<=0.0:return
	var target:=_target_minimum()
	if viewport==last_viewport and is_equal_approx(target,last_target):return
	last_viewport=viewport;last_target=target
	# Keep the persistent upper navigation clear. The central flexible
	# ScrollContainer takes overflow, while both primary actions stay fixed.
	var top_keep:=maxf(120.0,target*2.0+32.0)
	var available:=maxf(1.0,viewport.y-top_keep-12.0)
	var preferred:=maxf(target*2.0+130.0,viewport.y*.28)
	if native_layout:preferred=maxf(preferred,_native_panel_minimum(target).y)
	var height:=minf(available,preferred)
	offset_left=14.0;offset_right=-14.0
	offset_bottom=-12.0;offset_top=-12.0-height

func set_releases(names:Array,index:int)->void:
	syncing=true
	ridge_picker.clear()
	for label in names:ridge_picker.add_item(str(label))
	if index>=0 and index<ridge_picker.item_count:ridge_picker.select(index)
	syncing=false

func set_tires(available:Array,selected:String)->void:
	syncing=true
	tire_picker.clear()
	for id in available:
		var i:=CareerProgress.TIRE_IDS.find(id)
		if i<0:continue
		tire_picker.add_item(CareerProgress.TIRE_LABELS[i])
		tire_picker.set_item_metadata(tire_picker.item_count-1,id)
		if id==selected:tire_picker.select(tire_picker.item_count-1)
	syncing=false

func reflect(state:String,heading:float,power:float,range_mps:Vector2,release_index:int,tire_locked:bool,score:int,score_goal:int,hits:int,hit_goal:int,shots:int,passed:bool,handoff_pending:bool)->void:
	visible=state!="RUNNING" and not handoff_pending
	var ready:=state=="READY" and not handoff_pending
	var locked:=state in ["LOCKED","EQUIP UNAVAILABLE"]
	syncing=true
	power_slider.min_value=range_mps.x
	power_slider.max_value=range_mps.y
	power_slider.set_value_no_signal(clampf(power,range_mps.x,range_mps.y))
	aim_slider.set_value_no_signal(fposmod(heading,360.0))
	if release_index>=0 and release_index<ridge_picker.item_count:ridge_picker.select(release_index)
	syncing=false
	var compass:Array[String]=["N","NE","E","SE","S","SW","W","NW"]
	aim_label.text="DIRECTION  —" if locked else "DIRECTION  %.0f° %s"%[heading,compass[posmod(roundi(heading/45.0),8)]]
	power_label.text="RELEASE SPEED  —" if locked else "RELEASE SPEED  %.1f m/s"%power
	ridge_picker.disabled=not ready
	tire_picker.disabled=not ready or tire_locked
	aim_slider.editable=ready;power_slider.editable=ready
	launch_button.disabled=locked or handoff_pending or (ready and shots<=0)
	launch_button.text="LAUNCH  ▶" if ready else "LOCKED" if locked else ("CONTINUE TO CAREER  ▶" if passed else "CONTINUE  ▶")
	return_button.disabled=handoff_pending
	status_label.text="%s  •  SCORE %d / %d  •  HITS %d / %d  •  THROWS %d"%[state,score,score_goal,hits,hit_goal,shots]
	if state=="LOCKED":status_label.text="LOCKED  •  Clear the first four career stages"
	elif state=="EQUIP UNAVAILABLE":status_label.text="EQUIP UNAVAILABLE  •  Choose NO EQUIP in the garage"
	layout_for_viewport()
