class_name TrialRunHud
extends PanelContainer
## Optional presentation-only rolling telemetry. Aim, result, score, physics
## and navigation are still owned by each original mode. No input handling.
const FONT:=preload("res://assets/fonts/BebasNeue-Regular.ttf")
const INK:=Color("#102030e6")
const WHITE:=Color("#eaf3f8")
const CYAN:=Color("#8dd9e7")
const ORANGE:=Color("#ffab65")
var speed_label:Label
var peak_label:Label
var camera_label:Label
var objective_label:Label
var detail_label:Label
var speed_bar:ProgressBar
var bounds_width:=0.0
var active:=false

static func create_for(owner:Control)->TrialRunHud:
	var hud:=TrialRunHud.new()
	owner.add_child(hud)
	return hud

func _ready()->void:
	name="TrialLiveTelemetry"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	focus_mode=Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	grow_vertical=Control.GROW_DIRECTION_BEGIN
	var panel:=StyleBoxFlat.new()
	panel.bg_color=INK
	panel.border_color=ORANGE
	panel.border_width_left=3
	panel.corner_radius_top_right=8
	panel.corner_radius_bottom_right=8
	panel.content_margin_left=12
	panel.content_margin_right=12
	panel.content_margin_top=7
	panel.content_margin_bottom=7
	add_theme_stylebox_override("panel",panel)
	var stack:=VBoxContainer.new()
	stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation",3)
	add_child(stack)
	var row:=HBoxContainer.new()
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",7)
	stack.add_child(row)
	speed_label=_make_label("0",40,WHITE,true)
	speed_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(speed_label)
	peak_label=_make_label("PEAK 0",16,CYAN,true)
	peak_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(peak_label)
	speed_bar=ProgressBar.new()
	speed_bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	speed_bar.focus_mode=Control.FOCUS_NONE
	speed_bar.custom_minimum_size.y=5
	speed_bar.show_percentage=false
	speed_bar.min_value=0.
	speed_bar.max_value=1.
	var track:=StyleBoxFlat.new();track.bg_color=Color("#354a58");track.set_corner_radius_all(2)
	var fill:=StyleBoxFlat.new();fill.bg_color=CYAN;fill.set_corner_radius_all(2)
	speed_bar.add_theme_stylebox_override("background",track)
	speed_bar.add_theme_stylebox_override("fill",fill)
	stack.add_child(speed_bar)
	camera_label=_make_label("SKATE CAM  /  C",16,CYAN,true)
	stack.add_child(camera_label)
	objective_label=_make_label("",21,WHITE,true)
	objective_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(objective_label)
	detail_label=_make_label("",15,WHITE,false)
	detail_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(detail_label)
	hide()

func _make_label(value:String,font_size:int,color:Color,display:bool)->Label:
	var label:=Label.new()
	label.text=value
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	if display:label.add_theme_font_override("font",FONT)
	return label

func supported_viewport(view:Vector2)->bool:
	return view.x>=800. and view.y>=400.

func update_live(show_live:bool,speed_mps:float,peak_mps:float,cam:String,objective:String,detail:String,view:Vector2)->bool:
	active=show_live and supported_viewport(view)
	visible=active
	if not active:return false
	# Fixed position avoids HUD jitter while cameras change. Keep the centre
	# 44% of every supported viewport free of this optional running card.
	var width:=minf(338.,view.x*.28-24.)
	if not is_equal_approx(bounds_width,width):
		bounds_width=width
		speed_label.add_theme_font_size_override("font_size",34 if width<255. else 40)
		peak_label.add_theme_font_size_override("font_size",14 if width<255. else 16)
		offset_left=24.
		offset_right=24.+width
		offset_bottom=-32. # existing full-width progress strip remains visible
		offset_top=-180.
	# Move neither camera nor projected subject. Values are actual solver
	# speed/max-to-date; bar explicitly indicates the current/peak fraction.
	var speed:=maxf(0.,speed_mps*3.6) if is_finite(speed_mps) else 0.
	var peak:=maxf(speed,peak_mps*3.6) if is_finite(peak_mps) else speed
	speed_label.text="%03d KM/H"%roundi(speed)
	peak_label.text="PEAK %03d"%roundi(peak)
	speed_bar.value=clampf(speed/maxf(peak,0.001),0.,1.)
	camera_label.text=cam+"  /  C"
	objective_label.text=objective
	detail_label.text=detail
	return true

func inspection()->Dictionary:
	return {"active":active,"speed":speed_label.text,"peak":peak_label.text,"ratio":speed_bar.value,"camera":camera_label.text,"objective":objective_label.text,"detail":detail_label.text,"rect":get_global_rect(),"input_ignored":mouse_filter==Control.MOUSE_FILTER_IGNORE}
