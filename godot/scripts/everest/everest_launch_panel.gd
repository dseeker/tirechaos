class_name EverestLaunchPanel
extends PanelContainer
## Responsive player controls; emits intent only. Stage controller remains
## authoritative for eligibility, actual heading/power, launch and results.
signal requested_power(value:float)
signal requested_heading(value:float)
signal requested_tire(id:String)
signal primary_pressed
signal garage_pressed
signal camera_pressed
signal reset_pressed
var tire_picker:OptionButton
var power_slider:HSlider
var aim_slider:HSlider
var launch_button:Button
var garage_button:Button
var camera_button:Button
var reset_button:Button
var power_label:Label
var aim_label:Label
var summary:Label
var tip:Label
var syncing:=false
const GOLD=Color("#e9b86c")
const LIGHT=Color("#f0f7ff")
const MUTED=Color("#aebfd0")

func _ready()->void:
	name="EverestLaunchPanel"
	mouse_filter=Control.MOUSE_FILTER_STOP
	grow_vertical=Control.GROW_DIRECTION_BEGIN
	var skin:=StyleBoxFlat.new()
	skin.bg_color=Color("#101b27f2");skin.border_color=Color("#8da8be")
	skin.set_border_width_all(1);skin.set_corner_radius_all(10)
	skin.content_margin_left=18;skin.content_margin_right=18
	skin.content_margin_top=12;skin.content_margin_bottom=10
	add_theme_stylebox_override("panel",skin)
	var col:=VBoxContainer.new()
	col.add_theme_constant_override("separation",8)
	add_child(col)
	var title_row:=HBoxContainer.new()
	title_row.add_theme_constant_override("separation",12)
	col.add_child(title_row)
	var title:=_label("06  /  SUMMIT RELEASE",23,GOLD)
	title.add_theme_font_override("font",preload("res://assets/fonts/BebasNeue-Regular.ttf"))
	title_row.add_child(title)
	summary=_label("",17,LIGHT)
	summary.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	summary.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	title_row.add_child(summary)
	# Flow wraps at genuinely narrow logical viewports while preserving input
	# minimum widths. At normal desktop aspect it is a single control row.
	var line:=HFlowContainer.new()
	line.add_theme_constant_override("h_separation",14)
	line.add_theme_constant_override("v_separation",10)
	col.add_child(line)
	var tire_col:=VBoxContainer.new()
	tire_col.custom_minimum_size.x=204
	tire_col.add_child(_label("EARNED TIRE",13,MUTED))
	tire_picker=OptionButton.new()
	tire_picker.name="EverestTirePicker"
	tire_picker.custom_minimum_size=Vector2(204,45)
	tire_picker.add_theme_font_size_override("font_size",17)
	tire_picker.item_selected.connect(func(i:int):requested_tire.emit(str(tire_picker.get_item_metadata(i))))
	tire_col.add_child(tire_picker)
	line.add_child(tire_col)
	var power_col:=VBoxContainer.new()
	power_col.custom_minimum_size.x=230
	power_col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	power_label=_label("LAUNCH POWER",15,GOLD);power_col.add_child(power_label)
	power_slider=_slider(2,14,.1,10)
	power_slider.name="EverestPowerSlider"
	power_slider.value_changed.connect(func(value:float):
		if not syncing:requested_power.emit(value)
	)
	power_col.add_child(power_slider);line.add_child(power_col)
	var aim_col:=VBoxContainer.new()
	aim_col.custom_minimum_size.x=250
	aim_col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	aim_label=_label("DIRECTION",15,GOLD);aim_col.add_child(aim_label)
	aim_slider=_slider(0,359,1,90)
	aim_slider.name="EverestAimSlider"
	aim_slider.value_changed.connect(func(value:float):
		if not syncing:requested_heading.emit(value)
	)
	aim_col.add_child(aim_slider);line.add_child(aim_col)
	launch_button=_button("LAUNCH  ▶",Vector2(154,64),true)
	launch_button.name="EverestLaunchButton"
	launch_button.pressed.connect(func():primary_pressed.emit())
	line.add_child(launch_button)
	var actions:=HFlowContainer.new()
	actions.add_theme_constant_override("h_separation",10)
	actions.add_theme_constant_override("v_separation",6)
	col.add_child(actions)
	garage_button=_button("GARAGE  ▦",Vector2(118,44))
	garage_button.name="EverestGarageButton";garage_button.pressed.connect(func():garage_pressed.emit());actions.add_child(garage_button)
	camera_button=_button(TouchCopyReview.label("CAMERA [C]","CAMERA"),Vector2(118,44))
	camera_button.pressed.connect(func():camera_pressed.emit());actions.add_child(camera_button)
	reset_button=_button(TouchCopyReview.label("RESET STAGE [R]","RESET STAGE"),Vector2(156,44))
	reset_button.pressed.connect(func():reset_pressed.emit());actions.add_child(reset_button)
	tip=_label(TouchCopyReview.label("A/D aim  ·  W/S power  ·  SPACE launch  ·  Choose a heading; terrain decides the route.","SET AIM / POWER  ·  TAP LAUNCH  ·  Terrain decides the route."),14,MUTED)
	tip.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	tip.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tip.custom_minimum_size.x=300
	actions.add_child(tip)

func _label(text:String,font_size:int,tint:Color)->Label:
	var label:=Label.new()
	label.text=text
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",tint)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return label

func _slider(minimum:float,maximum:float,increment:float,initial:float)->HSlider:
	var slider:=HSlider.new()
	slider.min_value=minimum;slider.max_value=maximum;slider.step=increment
	slider.value=initial;slider.custom_minimum_size.y=43
	var background:=StyleBoxFlat.new();background.bg_color=Color("#354a5b")
	background.set_corner_radius_all(4);background.content_margin_top=6;background.content_margin_bottom=6
	var fill:=background.duplicate() as StyleBoxFlat;fill.bg_color=GOLD
	slider.add_theme_stylebox_override("slider",background)
	slider.add_theme_stylebox_override("grabber_area",fill)
	slider.add_theme_stylebox_override("grabber_area_highlight",fill)
	return slider

func _button(text:String,min_size:Vector2,primary:=false)->Button:
	var b:=Button.new();b.text=text;b.custom_minimum_size=min_size
	b.add_theme_font_size_override("font_size",21 if primary else 16)
	for kind in ["normal","hover","pressed","disabled"]:
		var bs:=StyleBoxFlat.new()
		if primary:
			bs.bg_color=Color("#ff793e") if kind=="normal" else Color("#ffb061") if kind=="hover" else Color("#de642d") if kind=="pressed" else Color("#42515c")
		else:
			bs.bg_color=Color("#33495a") if kind=="hover" else Color("#233544")
		bs.set_corner_radius_all(6);bs.set_border_width_all(1);bs.border_color=Color("#607e92")
		b.add_theme_stylebox_override(kind,bs)
	if primary:
		for item in ["font_color","font_hover_color","font_pressed_color"]:b.add_theme_color_override(item,Color("#111c26"))
		b.add_theme_color_override("font_disabled_color",Color("#b7c8d6"))
	return b

func set_tires(available:Array,selected:String)->void:
	tire_picker.clear()
	for id in available:
		var i:=CareerProgress.TIRE_IDS.find(id)
		if i<0:continue
		tire_picker.add_item(CareerProgress.TIRE_LABELS[i])
		tire_picker.set_item_metadata(tire_picker.item_count-1,id)
		if id==selected:tire_picker.select(tire_picker.item_count-1)

func reflect(state:String,heading:float,power:float,range_mps:Vector2,tire_locked:bool,score:int,hits:int,shots:int,passed:bool)->void:
	var ready:=state=="READY"
	var locked:=state in ["LOCKED","EQUIP UNAVAILABLE"]
	visible=state!="RUNNING"
	# Range bounds can emit value_changed even when values use no-signal setters.
	# A display sync must never overwrite the authoritative default/picked power.
	syncing=true
	power_slider.min_value=range_mps.x
	power_slider.max_value=range_mps.y
	power_slider.set_value_no_signal(clampf(power,range_mps.x,range_mps.y))
	aim_slider.set_value_no_signal(fposmod(heading,360.0))
	syncing=false
	var compass:Array[String]=["N","NE","E","SE","S","SW","W","NW"]
	var direction:=compass[roundi(fposmod(heading,360.0)/45.0)%8]
	power_label.text="LAUNCH POWER   %.1f m/s"%power
	aim_label.text="DIRECTION   %.0f° %s"%[heading,direction]
	power_slider.editable=ready;aim_slider.editable=ready
	tire_picker.disabled=not ready or tire_locked
	launch_button.disabled=locked or (ready and shots<=0)
	launch_button.text="LAUNCH  ▶" if ready else "LOCKED" if locked else "CONTINUE  ▶"
	summary.text="SCORE %d / 4000   ·   HITS %d / 8   ·   THROWS %d"%[score,hits,shots]
	tip.text=TouchCopyReview.label("A/D aim  ·  W/S power  ·  SPACE launch  ·  Tire locked for this stage.","SET AIM / POWER  ·  TAP LAUNCH  ·  Tire selection locked for this stage.") if ready and tire_locked else TouchCopyReview.label("A/D aim  ·  W/S power  ·  SPACE launch  ·  Heading is not a predicted route.","SET AIM / POWER  ·  TAP LAUNCH  ·  Heading is not a predicted route.") if ready else "Earn access in the career garage. No launch or score is available." if locked else ("Stage cleared. Continue to career, or wait for READY." if passed else "Continue to the next throw; score and unique hits are retained.")
	if TouchCopyReview.active() and ready and shots<=0:tip.text="NO THROWS AVAILABLE"
	reset_button.disabled=locked
