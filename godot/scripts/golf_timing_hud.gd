class_name GolfTimingHUD
extends Control
## Reusable, explicit golf-inspired controls. It owns UI state only; the
## calling game still validates each launch and controls its actual solver.
## Configure/sync never emit signals or launch. Holding fills and rebounds;
## ONLY explicit release (or accessible SET & LAUNCH) requests the shot.
signal angle_changed(value:float)
signal power_changed(value:float)
signal offset_changed(value:float)
signal launch_requested
const INK:=Color("#101820")
const PANEL:=Color("#192633")
const LINE:=Color("#354a58")
const CREAM:=Color("#f9efd8")
const CYAN:=Color("#8dd9e7")
const ORANGE:=Color("#ffab65")
const MUTED:=Color("#9bafbd")
const CHARGE_SECONDS:=1.6
const ANGLE_STEP:=.25
const POWER_STEP:=.25
const OFFSET_STEP:=.05
var angle_min:float=-12.
var angle_max:float=12.
var power_min:float=3.
var power_max:float=14.
var offset_min:float=-2.1
var offset_max:float=2.1
var offset_enabled:=true
var angle_value:=0.
var power_value:=3.
var offset_value:=0.
var launch_enabled:=true
var charging:=false
var charge_elapsed:=0.
var charge_focus_guard:=false
var configured:=false
var built:=false
var aim_dial:AimDial
var power_meter:PowerMeter
var angle_readout:Label
var power_readout:Label
var power_min_label:Label
var power_max_label:Label
var offset_readout:Label
var phase_label:Label
var offset_row:HBoxContainer
var offset_minus:Button
var offset_plus:Button
var charge_button:Button
var set_button:Button
var loft_box:VBoxContainer
var loft_input:SpinBox
var loft_minus:Button
var loft_plus:Button
var control_row:HBoxContainer
var aim_column:VBoxContainer
var power_column:VBoxContainer
var loft_steps:HBoxContainer
var loft_caption:Label
var loft_inline:HBoxContainer
var ring_compact_reflow:=false
var ring_touch_reflow_visited:=false
var ring_timing_shell:PanelContainer
var action_column:VBoxContainer
var layout_signature:=""

class AimDial extends Control:
	signal selected(t:float)
	signal stepped(direction:float)
	var fraction:=.5
	var full_circle:=false
	var enabled:=true
	var dragging:=false
	var touch_index:=-1
	func _ready()->void:
		custom_minimum_size=Vector2(228,76);focus_mode=Control.FOCUS_ALL
		mouse_filter=Control.MOUSE_FILTER_STOP;mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		tooltip_text=TouchCopyReview.label("Aim: click/drag the arc, or focus and use left/right arrows.","Tap or drag the aim dial to set your direction.")
		focus_entered.connect(queue_redraw);focus_exited.connect(queue_redraw);resized.connect(queue_redraw)
	func _geometry()->Vector3:
		if full_circle:return Vector3(size.x*.5,size.y*.5,maxf(10.,minf(size.x*.43,size.y*.5-7.)))
		return Vector3(size.x*.5,size.y-7.,maxf(10.,minf(size.x*.43,size.y-12.)))
	func _draw()->void:
		var g:=_geometry();var center:=Vector2(g.x,g.y);var radius:=g.z
		var base:=Color("#415461") if enabled else Color("#35424a")
		# Neutral is forward (up). On a full circle, rear/left/right
		# directions correspond to the real 360-degree golf launch.
		var arc_start:=-PI*1.5 if full_circle else -PI
		var arc_end:=PI*.5 if full_circle else 0.0
		var divisions:=16 if full_circle else 8
		draw_arc(center,radius,arc_start,arc_end,72 if full_circle else 48,base,4.0,true)
		draw_arc(center,radius-4.,arc_start,arc_end,72 if full_circle else 48,Color("#233442"),3.0,true)
		for i in divisions+1:
			var a:=lerpf(arc_start,arc_end,float(i)/float(divisions));var direction:=Vector2(cos(a),sin(a));var length:=8. if i%2==0 else 4.
			draw_line(center+direction*(radius-length),center+direction*(radius+2.),Color("#91adb9") if i==divisions/2 else base,1.5,true)
		var theta:=lerpf(arc_start,arc_end,fraction);var needle:=Vector2(cos(theta),sin(theta));var accent:=GolfTimingHUD.ORANGE if enabled else GolfTimingHUD.MUTED
		draw_line(center,center+needle*(radius-3.),accent,4.0,true);draw_circle(center,5.,accent,true,-1.,true)
		var tip:=center+needle*radius
		draw_arc(tip,5.,0.,TAU,20,accent,2.,true)
		if has_focus():draw_rect(Rect2(Vector2(1,1),size-Vector2(2,2)),GolfTimingHUD.CYAN,false,1.5)
	func _select(p:Vector2)->void:
		var g:=_geometry();var center:=Vector2(g.x,g.y);var d:=p-center
		# True semicircle pointer; the lower half clamps to its nearest end.
		if d.length()<3.:return
		if full_circle:
			selected.emit(fposmod(atan2(d.y,d.x)+PI*1.5,TAU)/TAU)
			return
		var a:=atan2(minf(-.001,d.y),d.x)
		selected.emit(clampf((a+PI)/PI,0.,1.))
	func _gui_input(event:InputEvent)->void:
		if not enabled:return
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			dragging=event.pressed
			if dragging:grab_focus();_select(event.position)
			accept_event()
		elif event is InputEventMouseMotion and dragging:
			_select(event.position);accept_event()
		elif event is InputEventScreenTouch:
			if not ExperimentalFeatures.runtime_requested(&"touch_first_controls"):
				dragging=event.pressed
				if dragging:_select(event.position)
			elif event.pressed and touch_index<0 and not event.canceled and TouchFirstProfile.claim_custom(self,event.index,event.position):
				touch_index=event.index
				dragging=true
				grab_focus()
				_select(event.position)
			elif event.index==touch_index:
				touch_index=-1
				dragging=false
			accept_event()
		elif event is InputEventScreenDrag and dragging:
			if not ExperimentalFeatures.runtime_requested(&"touch_first_controls") or event.index==touch_index:_select(event.position)
			accept_event()
		elif event.is_action_pressed("ui_left",true):stepped.emit(-1.);accept_event()
		elif event.is_action_pressed("ui_right",true):stepped.emit(1.);accept_event()

	func touch_review_active()->bool:return enabled
	func touch_review_continue(event:InputEvent,local:Vector2)->void:
		if event.index!=touch_index:return
		if event is InputEventScreenDrag and dragging and enabled:_select(local)
		elif event is InputEventScreenTouch and not event.pressed:touch_review_cancel()
	func touch_review_cancel()->void:
		touch_index=-1
		dragging=false

class PowerMeter extends Control:
	signal selected(t:float)
	signal stepped(direction:float)
	var fraction:=0.
	var enabled:=true
	var charging:=false
	var dragging:=false
	var touch_index:=-1
	func _ready()->void:
		custom_minimum_size=Vector2(240,62);focus_mode=Control.FOCUS_ALL
		mouse_filter=Control.MOUSE_FILTER_STOP;mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		tooltip_text=TouchCopyReview.label("Click/drag to set exact manual power, or hold the release button to time the moving meter. Focus and use arrows for precision.","Tap or drag to set power, or hold the charge button and release when the moving meter reaches your desired power.")
		focus_entered.connect(queue_redraw);focus_exited.connect(queue_redraw);resized.connect(queue_redraw)
	func _draw()->void:
		var bar:=Rect2(Vector2(5.,14.),Vector2(maxf(2.,size.x-10.),28.))
		draw_rect(bar,Color("#0b141c"),true)
		var n:=14
		for i in n:
			var t:=float(i)/float(n);var low:=GolfTimingHUD.CYAN;var high:=GolfTimingHUD.ORANGE
			var col:=low.lerp(high,smoothstep(.35,1.,t)) if enabled else GolfTimingHUD.MUTED
			var filled:=clampf(fraction*float(n)-float(i),0.,1.)
			var cell:=Rect2(bar.position+Vector2(t*bar.size.x+1,2),Vector2(maxf(1.,bar.size.x/float(n)-2),bar.size.y-4))
			draw_rect(cell,Color("#273b46"),true)
			if filled>0.:draw_rect(Rect2(cell.position,Vector2(cell.size.x*filled,cell.size.y)),col,true)
		var x:=bar.position.x+bar.size.x*fraction;var caret:=PackedVector2Array([Vector2(x-5,bar.position.y-4),Vector2(x+5,bar.position.y-4),Vector2(x,bar.position.y+2)])
		draw_colored_polygon(caret,GolfTimingHUD.CREAM if enabled else GolfTimingHUD.MUTED)
		for i in 5:
			var tx:=bar.position.x+bar.size.x*float(i)/4.
			draw_line(Vector2(tx,bar.end.y+2),Vector2(tx,bar.end.y+6),GolfTimingHUD.MUTED,1.,true)
		if charging:draw_rect(bar.grow(1.),GolfTimingHUD.ORANGE,false,1.5)
		if has_focus():draw_rect(Rect2(Vector2(1,1),size-Vector2(2,2)),GolfTimingHUD.CYAN,false,1.5)
	func _select(p:Vector2)->void:selected.emit(clampf((p.x-5.)/maxf(1.,size.x-10.),0.,1.))
	func _gui_input(event:InputEvent)->void:
		if not enabled or charging:return
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			dragging=event.pressed
			if dragging:grab_focus();_select(event.position)
			accept_event()
		elif event is InputEventMouseMotion and dragging:
			_select(event.position);accept_event()
		elif event is InputEventScreenTouch:
			if not ExperimentalFeatures.runtime_requested(&"touch_first_controls"):
				dragging=event.pressed
				if dragging:_select(event.position)
			elif event.pressed and touch_index<0 and not event.canceled and TouchFirstProfile.claim_custom(self,event.index,event.position):
				touch_index=event.index
				dragging=true
				grab_focus()
				_select(event.position)
			elif event.index==touch_index:
				touch_index=-1
				dragging=false
			accept_event()
		elif event is InputEventScreenDrag and dragging:
			if not ExperimentalFeatures.runtime_requested(&"touch_first_controls") or event.index==touch_index:_select(event.position)
			accept_event()
		elif event.is_action_pressed("ui_left",true) or event.is_action_pressed("ui_down",true):stepped.emit(-1.);accept_event()
		elif event.is_action_pressed("ui_right",true) or event.is_action_pressed("ui_up",true):stepped.emit(1.);accept_event()

	func touch_review_active()->bool:return enabled and not charging
	func touch_review_continue(event:InputEvent,local:Vector2)->void:
		if event.index!=touch_index:return
		if event is InputEventScreenDrag and dragging and enabled and not charging:_select(local)
		elif event is InputEventScreenTouch and not event.pressed:touch_review_cancel()
	func touch_review_cancel()->void:
		touch_index=-1
		dragging=false

func _style(bg:Color,border:Color,radius:=7)->StyleBoxFlat:
	var s:=StyleBoxFlat.new();s.bg_color=bg;s.border_color=border;s.set_border_width_all(1);s.set_corner_radius_all(radius)
	s.content_margin_left=8;s.content_margin_right=8;s.content_margin_top=3;s.content_margin_bottom=3
	return s
func _label(words:String,px:int,color:Color=CREAM)->Label:
	var l:=Label.new();l.text=words;l.add_theme_font_size_override("font_size",px);l.add_theme_color_override("font_color",color);l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l
func _button(words:String,accent:=false)->Button:
	var b:=Button.new();b.text=words;b.focus_mode=Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size",17 if accent else 15)
	b.add_theme_color_override("font_color",INK if accent else CREAM)
	b.add_theme_color_override("font_hover_color",INK if accent else CREAM)
	b.add_theme_color_override("font_pressed_color",INK if accent else CREAM)
	b.add_theme_color_override("font_disabled_color",MUTED)
	b.add_theme_stylebox_override("normal",_style(ORANGE if accent else PANEL,ORANGE if accent else LINE))
	b.add_theme_stylebox_override("hover",_style(Color("#ffd0a4") if accent else Color("#314553"),ORANGE if accent else CYAN))
	b.add_theme_stylebox_override("pressed",_style(Color("#ffc17d") if accent else Color("#233a48"),ORANGE))
	b.add_theme_stylebox_override("disabled",_style(PANEL,LINE))
	var focus:=_style(Color.TRANSPARENT,CYAN);focus.set_border_width_all(2);b.add_theme_stylebox_override("focus",focus)
	return b
func _ready()->void:
	custom_minimum_size=Vector2(495,166);size_flags_horizontal=Control.SIZE_EXPAND_FILL;mouse_filter=Control.MOUSE_FILTER_PASS
	var shell:=PanelContainer.new();shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);shell.add_theme_stylebox_override("panel",_style(Color("#101820ee"),LINE));add_child(shell)
	ring_timing_shell=shell
	shell.minimum_size_changed.connect(_sync_ring_touch_minimum)
	var body:=VBoxContainer.new();body.add_theme_constant_override("separation",3);shell.add_child(body)
	var header:=HBoxContainer.new();body.add_child(header)
	var title:=_label(TouchCopyReview.label("SHOT CONTROL  /  MANUAL","SHOT CONTROL  /  TOUCH"),15,CYAN);header.add_child(title)
	var spacer:=Control.new();spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(spacer)
	phase_label=_label(TouchCopyReview.label("SET YOUR LINE","SET AIM + POWER"),14,ORANGE);header.add_child(phase_label)
	var row:=HBoxContainer.new();control_row=row;row.add_theme_constant_override("separation",14);body.add_child(row)
	var aim_box:=VBoxContainer.new();aim_column=aim_box;aim_box.custom_minimum_size.x=238;aim_box.size_flags_horizontal=Control.SIZE_SHRINK_CENTER;aim_box.add_theme_constant_override("separation",1);row.add_child(aim_box)
	angle_readout=_label("AIM   0.0°",20);angle_readout.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;aim_box.add_child(angle_readout)
	_build_aim_dial()
	var power_box:=VBoxContainer.new();power_column=power_box;power_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL;power_box.add_theme_constant_override("separation",1);row.add_child(power_box)
	power_readout=_label("POWER   3.00 m/s",20);power_readout.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;power_box.add_child(power_readout)
	power_meter=PowerMeter.new();power_meter.size_flags_horizontal=Control.SIZE_EXPAND_FILL;power_box.add_child(power_meter)
	power_meter.selected.connect(func(t:float):_set_power(lerpf(power_min,power_max,t)))
	power_meter.stepped.connect(func(d:float):_set_power(power_value+d*POWER_STEP))
	var power_range:=HBoxContainer.new();power_box.add_child(power_range)
	power_min_label=_label("MIN",14,MUTED);power_range.add_child(power_min_label)
	var range_space:=Control.new();range_space.size_flags_horizontal=Control.SIZE_EXPAND_FILL;power_range.add_child(range_space)
	power_max_label=_label("MAX",14,MUTED);power_range.add_child(power_max_label)
	loft_box=VBoxContainer.new();loft_box.custom_minimum_size.x=170;loft_box.add_theme_constant_override("separation",4);row.add_child(loft_box)
	loft_caption=_label("TOSS LOFT",18,CYAN);loft_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;loft_box.add_child(loft_caption)
	loft_input=SpinBox.new();loft_input.custom_minimum_size=Vector2(170,40);loft_input.suffix="°";loft_input.tooltip_text="Set toss elevation in degrees. Edit the numeric value or use the buttons.";loft_input.get_line_edit().add_theme_font_size_override("font_size",20);loft_input.get_line_edit().alignment=HORIZONTAL_ALIGNMENT_CENTER;loft_box.add_child(loft_input)
	loft_steps=HBoxContainer.new();loft_steps.add_theme_constant_override("separation",6);loft_box.add_child(loft_steps)
	loft_minus=_button("− 1°");loft_minus.custom_minimum_size=Vector2(80,34);loft_steps.add_child(loft_minus);loft_minus.pressed.connect(func():loft_input.value-=loft_input.step)
	loft_plus=_button("+ 1°");loft_plus.custom_minimum_size=Vector2(80,34);loft_steps.add_child(loft_plus);loft_plus.pressed.connect(func():loft_input.value+=loft_input.step)
	loft_box.hide()
	var action_box:=VBoxContainer.new();action_column=action_box;action_box.custom_minimum_size.x=180;action_box.add_theme_constant_override("separation",4);row.add_child(action_box)
	charge_button=_button("HOLD TO\nCHARGE",true);charge_button.custom_minimum_size=Vector2(180,58);charge_button.tooltip_text=TouchCopyReview.label("Hold, watch the moving meter, release to launch. Max does not auto-fire.","Touch and hold; release to launch at the displayed power. Max does not auto-fire.");action_box.add_child(charge_button)
	charge_button.button_down.connect(_begin_charge);charge_button.button_up.connect(_release_charge)
	charge_button.focus_exited.connect(func():if charging and charge_focus_guard:_cancel_charge())
	set_button=_button(TouchCopyReview.label("LAUNCH SET POWER","TAP TO LAUNCH ▶"));set_button.custom_minimum_size=Vector2(180,40);set_button.tooltip_text=TouchCopyReview.label("Accessible manual launch using the exact displayed settings. No timing required.","Tap to launch with the displayed settings. No charge timing required.");action_box.add_child(set_button);set_button.pressed.connect(_manual_launch)
	# Presentation only: keep the original action, size, margins, focus and
	# charge hierarchy; distinguish the exact direct touch launch by contrast.
	if TouchCopyReview.active():
		set_button.add_theme_stylebox_override("normal",_style(Color("#254958"),CYAN))
		set_button.add_theme_stylebox_override("hover",_style(Color("#355767"),CYAN))
		set_button.add_theme_stylebox_override("pressed",_style(Color("#1b3c49"),ORANGE))
	# Input help stays in tooltips and the mode's compact footer;
	# the shot dock does not duplicate its own numerical readouts.
	built=true;resized.connect(_layout_for_width);_refresh();set_process(false)
func _build_aim_dial()->void:
	# Construct in the labelled aim column, not as an ordinary HSlider.
	var aim_box:=angle_readout.get_parent() as VBoxContainer
	aim_dial=AimDial.new();aim_dial.size_flags_horizontal=Control.SIZE_EXPAND_FILL;aim_box.add_child(aim_dial)
	aim_dial.selected.connect(func(t:float):_set_angle(lerpf(angle_min,angle_max,t)))
	aim_dial.stepped.connect(func(d:float):_set_angle(angle_value+d*ANGLE_STEP))
	offset_row=HBoxContainer.new();offset_row.add_theme_constant_override("separation",6);offset_row.size_flags_horizontal=Control.SIZE_SHRINK_CENTER;aim_box.add_child(offset_row)
	offset_minus=_button("−");offset_minus.custom_minimum_size=Vector2(43,30);offset_row.add_child(offset_minus);offset_minus.tooltip_text="Move starting position left";offset_minus.pressed.connect(func():_set_offset(offset_value-OFFSET_STEP))
	offset_readout=_label("START  0.00 m",15,CYAN);offset_readout.custom_minimum_size.x=125;offset_readout.size_flags_horizontal=Control.SIZE_EXPAND_FILL;offset_readout.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;offset_row.add_child(offset_readout)
	offset_plus=_button("+");offset_plus.custom_minimum_size=Vector2(43,30);offset_row.add_child(offset_plus);offset_plus.tooltip_text="Move starting position right";offset_plus.pressed.connect(func():_set_offset(offset_value+OFFSET_STEP))
func configure_loft(lo_min:float,lo_max:float,lo_step:float)->SpinBox:
	loft_input.min_value=lo_min;loft_input.max_value=lo_max;loft_input.step=lo_step;loft_input.value=lo_min;loft_box.show()
	_refresh();return loft_input
func configure(a_min:float,a_max:float,p_min:float,p_max:float,o_min:float,o_max:float,allow_offset:=true)->void:
	for x in [a_min,a_max,p_min,p_max,o_min,o_max]:
		if not is_finite(float(x)):return
	var new_a_min:=minf(a_min,a_max);var new_a_max:=maxf(a_min,a_max)
	var new_p_min:=minf(p_min,p_max);var new_p_max:=maxf(p_min,p_max)
	var new_o_min:=minf(o_min,o_max);var new_o_max:=maxf(o_min,o_max)
	var changed:=not configured or new_a_min!=angle_min or new_a_max!=angle_max or new_p_min!=power_min or new_p_max!=power_max or new_o_min!=offset_min or new_o_max!=offset_max or offset_enabled!=allow_offset
	if changed and charging:_cancel_charge()
	angle_min=new_a_min;angle_max=new_a_max;power_min=new_p_min;power_max=new_p_max;offset_min=new_o_min;offset_max=new_o_max;offset_enabled=allow_offset
	if not configured:
		angle_value=clampf(0.,angle_min,angle_max);power_value=power_min;offset_value=clampf(0.,offset_min,offset_max)
	configured=true;sync_values(angle_value,power_value,offset_value)
func sync_values(angle:float,power:float,offset:float)->void:
	if is_finite(angle):angle_value=clampf(angle,angle_min,angle_max)
	if is_finite(power):power_value=clampf(power,power_min,power_max)
	if is_finite(offset):offset_value=clampf(offset,offset_min,offset_max)
	_refresh()
func set_launch_enabled(enabled:bool)->void:
	if launch_enabled==enabled:return
	launch_enabled=enabled
	if not enabled and charging:_cancel_charge()
	_refresh()
func _quantized(value:float,low:float,high:float,step:float)->float:
	if value<=low:return low
	if value>=high:return high
	return clampf(low+roundf((value-low)/step)*step,low,high)
func _set_angle(value:float)->void:
	if not launch_enabled or charging:return
	var next:=_quantized(value,angle_min,angle_max,ANGLE_STEP)
	if not is_equal_approx(next,angle_value):angle_value=next;angle_changed.emit(next)
	_refresh()
func _set_power(value:float,from_charge:=false)->void:
	if not launch_enabled or (charging and not from_charge):return
	var next:=_quantized(value,power_min,power_max,POWER_STEP)
	if not is_equal_approx(next,power_value):power_value=next;power_changed.emit(next)
	_refresh()
func _set_offset(value:float)->void:
	if not launch_enabled or charging or not offset_enabled:return
	var next:=_quantized(value,offset_min,offset_max,OFFSET_STEP)
	if not is_equal_approx(next,offset_value):offset_value=next;offset_changed.emit(next)
	_refresh()
func _begin_charge()->void:
	if not launch_enabled or charging:return
	charging=true;charge_focus_guard=charge_button.has_focus();charge_elapsed=0.;_set_power(power_min,true);set_process(true);_refresh()
func _process(delta:float)->void:
	if not charging:return
	charge_elapsed+=maxf(0.,delta)
	var phase:=fposmod(charge_elapsed/CHARGE_SECONDS,2.0);var ratio:=1.-absf(1.-phase)
	_set_power(lerpf(power_min,power_max,ratio),true)
func _release_charge()->void:
	if not charging:return
	# Godot can emit button_up when a modal pause interrupts a held button.
	# That is cancellation, not a deliberate release from the player.
	if not is_inside_tree() or get_tree().paused or (charge_focus_guard and not charge_button.has_focus()):_cancel_charge();return
	charging=false;charge_focus_guard=false;set_process(false);_refresh()
	if launch_enabled:launch_requested.emit()
func _manual_launch()->void:
	if launch_enabled and not charging and is_inside_tree() and not get_tree().paused:launch_requested.emit()
func _cancel_charge()->void:
	charging=false;charge_focus_guard=false;charge_elapsed=0.;set_process(false);_refresh()
func _notification(what:int)->void:
	if what not in [NOTIFICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:return
	if charging:_cancel_charge()
	# A paused/modal pointer release is no longer an active aim or meter drag.
	if is_instance_valid(aim_dial):aim_dial.dragging=false
	if is_instance_valid(power_meter):power_meter.dragging=false
func _ratio(value:float,low:float,high:float)->float:
	return clampf((value-low)/maxf(.001,high-low),0.,1.)
func _set_ring_compact_reflow(enabled:bool)->void:
	if ring_compact_reflow==enabled:return
	# Existing actual SpinBox/buttons are reparented, never replaced; their
	# settings, input signals and editable state remain authoritative.
	var focus:=get_viewport().gui_get_focus_owner()
	var keep_focus:=is_instance_valid(focus) and (focus==loft_input or loft_input.is_ancestor_of(focus) or focus==loft_plus or focus==loft_minus)
	if enabled:
		loft_box.reparent(power_column,false)
		loft_inline=HBoxContainer.new()
		loft_inline.add_theme_constant_override("separation",4)
		loft_box.add_child(loft_inline)
		loft_input.reparent(loft_inline,false)
		loft_steps.reparent(loft_inline,false)
		loft_box.custom_minimum_size.x=222.
		# The compact numeric input identifies itself; no extra caption row.
		loft_caption.hide()
		loft_input.prefix="LOFT"
		loft_input.custom_minimum_size=Vector2(124,44)
		loft_input.get_line_edit().add_theme_font_size_override("font_size",18)
		loft_minus.custom_minimum_size=Vector2(45,44)
		loft_plus.custom_minimum_size=Vector2(45,44)
		loft_minus.text="−1°"
		loft_plus.text="+1°"
		loft_steps.add_theme_constant_override("separation",4)
		custom_minimum_size.y=184.
		power_meter.custom_minimum_size.y=54.
		offset_minus.custom_minimum_size=Vector2(44,44)
		offset_plus.custom_minimum_size=Vector2(44,44)
		set_button.custom_minimum_size.y=44.
	else:
		loft_input.reparent(loft_box,false)
		loft_steps.reparent(loft_box,false)
		if is_instance_valid(loft_inline):
			loft_box.remove_child(loft_inline)
			loft_inline.queue_free()
			loft_inline=null
		loft_box.reparent(control_row,false)
		control_row.move_child(loft_box,2)
		loft_box.custom_minimum_size.x=170.
		loft_caption.show()
		loft_input.prefix=""
		loft_input.custom_minimum_size=Vector2(170,40)
		loft_input.get_line_edit().add_theme_font_size_override("font_size",20)
		loft_minus.custom_minimum_size=Vector2(80,34)
		loft_plus.custom_minimum_size=Vector2(80,34)
		loft_minus.text="− 1°"
		loft_plus.text="+ 1°"
		loft_steps.add_theme_constant_override("separation",6)
		custom_minimum_size.y=166.
		power_meter.custom_minimum_size.y=62.
		offset_minus.custom_minimum_size=Vector2(43,30)
		offset_plus.custom_minimum_size=Vector2(43,30)
		set_button.custom_minimum_size.y=40.
	ring_compact_reflow=enabled
	if keep_focus and is_instance_valid(focus):focus.grab_focus()

func _layout_for_width()->void:
	if not built:return
	# A compact no-offset golf dock needs a genuinely compact minimum,
	# not a 680px control with 700px descendants overflowing its edges.
	# Preserve the large desktop dial, readable actions and extra loft /
	# offset controls whenever actual width permits.
	var has_loft:=loft_box.visible
	var reflow:=has_loft and ExperimentalFeatures.runtime_requested(&"ring_compact_loft_hud") and get_viewport().get_visible_rect().size.x<900.
	var compact:=size.x<720.0 or reflow
	var signature:="%s:%s:%s:%s"%[compact,offset_enabled,has_loft,reflow]
	if signature==layout_signature:return
	layout_signature=signature
	_set_ring_compact_reflow(reflow)
	custom_minimum_size.x=620.0 if reflow else ((560.0 if offset_enabled else 495.0)+(178.0 if has_loft else 0.0))
	control_row.add_theme_constant_override("separation",8 if compact else 14)
	aim_column.custom_minimum_size.x=(225.0 if reflow else 223.0) if compact and offset_enabled else (145.0 if compact else 238.0)
	aim_dial.custom_minimum_size.x=145.0 if compact else 228.0
	power_meter.custom_minimum_size.x=145.0 if compact else 240.0
	action_column.custom_minimum_size.x=158.0 if compact else 180.0
	charge_button.custom_minimum_size.x=action_column.custom_minimum_size.x
	set_button.custom_minimum_size.x=action_column.custom_minimum_size.x
	angle_readout.add_theme_font_size_override("font_size",17 if compact else 20)
	power_readout.add_theme_font_size_override("font_size",16 if compact else 20)
## Numeric target policy for the real adapter's measured logical floor.
## Does not claim a native device when a test supplies a larger number.
static func ring_touch_target_minima(minimum:float,compact:bool)->Dictionary:
	var floor_size:=maxf(44.0,minimum) if is_finite(minimum) else 44.0
	return {
		"floor":floor_size,
		"offset":Vector2(maxf(44.0 if compact else 43.0,floor_size),floor_size),
		"loft_input":Vector2(maxf(124.0 if compact else 170.0,floor_size),floor_size),
		"loft_step":Vector2(maxf(45.0 if compact else 80.0,floor_size),floor_size),
		"power_y":maxf(54.0 if compact else 62.0,floor_size),
		"manual_y":floor_size,
		"charge_y":maxf(58.0,floor_size)
	}

func _sync_ring_touch_minimum()->void:
	# The original fixed Control minimum can lag the actual nested shell
	# minimum after touch target sizing (observed wide offset bottom +4px).
	# Advertise the real content height to the parent dock, never reduce a
	# target or normalize an unrelated/desktop/negative presentation.
	if not built or not is_instance_valid(ring_timing_shell) or not loft_box.visible:return
	if not ExperimentalFeatures.runtime_requested(&"ring_compact_loft_hud") or not ExperimentalFeatures.runtime_requested(&"touch_first_controls"):return
	if not is_instance_valid(TouchFirstProfile.adapter(self)):return
	var required:=maxf(184.0 if ring_compact_reflow else 166.0,ring_timing_shell.get_combined_minimum_size().y)
	if not is_equal_approx(custom_minimum_size.y,required):custom_minimum_size.y=required

func _refresh()->void:
	if not built:return
	_layout_for_width()
	angle_readout.text="AIM   %+.1f°"%angle_value
	power_readout.text="POWER   %.2f m/s"%power_value
	power_min_label.text="MIN %.1f"%power_min;power_max_label.text="MAX %.1f"%power_max
	offset_readout.text="START   %+.2f m"%offset_value
	phase_label.text="RELEASE TO LAUNCH" if charging else (TouchCopyReview.label("SET YOUR LINE","SET AIM + POWER") if launch_enabled else "SHOT IN PROGRESS")
	aim_dial.full_circle=angle_max-angle_min>=359.0
	aim_dial.custom_minimum_size.y=94.0 if aim_dial.full_circle else 76.0
	if ExperimentalFeatures.runtime_requested(&"touch_first_controls"):
		var touch:Variant=TouchFirstProfile.adapter(self)
		if is_instance_valid(touch):
			var minimum:float=touch.target_minimum()
			aim_dial.custom_minimum_size.y=maxf(aim_dial.custom_minimum_size.y,minimum)
			if ring_compact_reflow:ring_touch_reflow_visited=true
			if ring_touch_reflow_visited and ExperimentalFeatures.runtime_requested(&"ring_compact_loft_hud"):
				# Only a real visited Ring reflow may override the generic
				# meter baseline. On widening restore the original wide bases
				# with the same real touch floor, never compact-normalize
				# stock, explicit-negative or an initially wide session.
				var target:=ring_touch_target_minima(minimum,ring_compact_reflow)
				offset_minus.custom_minimum_size=target.offset;offset_plus.custom_minimum_size=target.offset
				loft_input.custom_minimum_size=target.loft_input
				loft_minus.custom_minimum_size=target.loft_step;loft_plus.custom_minimum_size=target.loft_step
				power_meter.custom_minimum_size.y=float(target.power_y)
				set_button.custom_minimum_size.y=float(target.manual_y)
				charge_button.custom_minimum_size.y=float(target.charge_y)
				var compact_width:=size.x<720.0 or ring_compact_reflow
				var measured_floor:float=target.floor
				aim_dial.custom_minimum_size.x=maxf(145.0 if compact_width else 228.0,measured_floor)
				power_meter.custom_minimum_size.x=maxf(145.0 if compact_width else 240.0,measured_floor)
				set_button.custom_minimum_size.x=maxf(action_column.custom_minimum_size.x,measured_floor)
				charge_button.custom_minimum_size.x=maxf(action_column.custom_minimum_size.x,measured_floor)
			else:power_meter.custom_minimum_size.y=maxf(62.0,minimum)
	aim_dial.fraction=_ratio(angle_value,angle_min,angle_max);aim_dial.enabled=launch_enabled and not charging
	if not aim_dial.enabled:aim_dial.dragging=false
	aim_dial.queue_redraw()
	power_meter.fraction=_ratio(power_value,power_min,power_max);power_meter.enabled=launch_enabled;power_meter.charging=charging
	if not launch_enabled or charging:power_meter.dragging=false
	power_meter.queue_redraw()
	offset_row.visible=offset_enabled;offset_minus.disabled=not launch_enabled or charging;offset_plus.disabled=not launch_enabled or charging
	charge_button.disabled=not launch_enabled;charge_button.text="RELEASE\nTO LAUNCH" if charging else "HOLD TO\nCHARGE"
	set_button.disabled=not launch_enabled or charging
	loft_input.editable=launch_enabled and not charging;loft_minus.disabled=not launch_enabled or charging;loft_plus.disabled=not launch_enabled or charging
	_sync_ring_touch_minimum()
