class_name CareerLaunchInstrument
extends HBoxContainer
## Optional READY presentation/interaction for existing authoritative career sliders.
## No launch, timing, power-up, tire seat, score, physics or camera callback here.
## Real input writes each original HSlider.value; original value_changed paths
## remain authoritative, including tire-specific ranges and radial compass.
const AZURE:=Color("#8dd9e7")
const AMBER:=Color("#ffab65")
const INK:=Color("#101b25")
const CREAM:=Color("#f9efd8")
const MUTED:=Color("#91abb9")
var angle:Dial
var power:Meter
var heading:Label
var energy:Label

class InputInstrument extends Control:
	var source:HSlider
	var mouse_held:=false
	var touch_id:=-1
	var enabled:=true
	func _ready()->void:
		focus_mode=Control.FOCUS_ALL
		mouse_filter=Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		focus_entered.connect(queue_redraw)
		focus_exited.connect(_cancel)
		visibility_changed.connect(_cancel)
		resized.connect(queue_redraw)
	func _notification(what:int)->void:
		if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:_cancel()
	func _cancel()->void:
		mouse_held=false;touch_id=-1
		queue_redraw()
	func sync_available(on:bool)->void:
		if enabled==on:return
		enabled=on
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
		if not enabled:_cancel()
		queue_redraw()
	func available()->bool:return enabled and is_instance_valid(source) and source.editable and is_visible_in_tree()
	func fraction()->float:
		return clampf((source.value-source.min_value)/maxf(0.0001,source.max_value-source.min_value),0.,1.) if is_instance_valid(source) else 0.
	func write_fraction(f:float)->void:
		if available():source.value=lerpf(source.min_value,source.max_value,clampf(f,0.,1.))
	func choose(_point:Vector2)->void:pass
	func _gui_input(event:InputEvent)->void:
		# Always consume a physical press/release over this real UI surface.
		# Never let it reach the world's drag-to-launch _unhandled_input.
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed and available() and touch_id<0:
				mouse_held=true;grab_focus();choose(event.position)
			elif not event.pressed:mouse_held=false
			accept_event()
		elif event is InputEventMouseMotion and mouse_held:
			if available():choose(event.position)
			else:_cancel()
			accept_event()
		elif event is InputEventScreenTouch:
			if event.pressed and available() and touch_id<0 and not mouse_held:
				touch_id=event.index;grab_focus();choose(event.position)
			elif not event.pressed and event.index==touch_id:touch_id=-1
			accept_event()
		elif event is InputEventScreenDrag and event.index==touch_id:
			if available():choose(event.position)
			else:_cancel()
			accept_event()
		elif available() and event.is_action_pressed("ui_left",true):
			source.value-=source.step;accept_event()
		elif available() and event.is_action_pressed("ui_right",true):
			source.value+=source.step;accept_event()
		elif available() and event is InputEventKey and event.pressed:
			if event.keycode==KEY_HOME:source.value=source.min_value;accept_event()
			elif event.keycode==KEY_END:source.value=source.max_value;accept_event()
	func _focus_ring()->void:
		if has_focus():draw_rect(Rect2(Vector2(1,1),size-Vector2(2,2)),CareerLaunchInstrument.AZURE,false,1.5)

class Dial extends InputInstrument:
	var radial:=false
	func _ready()->void:
		super._ready()
		custom_minimum_size=Vector2(142,94)
		tooltip_text="Select direction: click or drag the compass. Left/right arrows make precise adjustments. Release sets direction only."
	func _geometry()->Vector3:
		return Vector3(size.x*.5,size.y*.5,maxf(12.,minf(size.x*.5-10.,size.y*.5-8.)))
	func choose(point:Vector2)->void:
		if not available():return
		var g:=_geometry()
		var d:=point-Vector2(g.x,g.y)
		if d.length()<3.:return
		# Signed relative forward is up; radial compass North is up.
		# Two equivalent endpoints are deliberately not silently offset.
		var bearing:=rad_to_deg(atan2(d.x,-d.y))
		var value:=fposmod(bearing,360.) if radial else bearing
		source.value=clampf(value,source.min_value,source.max_value)
	func _draw()->void:
		if not is_instance_valid(source):return
		var g:=_geometry();var c:=Vector2(g.x,g.y);var r:=g.z
		draw_circle(c,r+4.,Color("#101a23"),true,-1.,true)
		draw_arc(c,r,-PI*.5,PI*1.5,72,Color("#344f60"),4.,true)
		for i in 16:
			var a:=TAU*float(i)/16.
			var v:=Vector2(sin(a),-cos(a))
			draw_line(c+v*(r-(9. if i%4==0 else 4.)),c+v*r,CareerLaunchInstrument.AZURE if i%4==0 else CareerLaunchInstrument.MUTED,1.5,true)
		var theta:=deg_to_rad(source.value)
		var dir:=Vector2(sin(theta),-cos(theta))
		var accent:=CareerLaunchInstrument.AZURE if enabled else CareerLaunchInstrument.MUTED
		draw_line(c-dir*10.,c+dir*(r-5.),accent,3.5,true)
		draw_colored_polygon(PackedVector2Array([c+dir*(r-1.),c+dir*(r-13.)+dir.orthogonal()*6.,c+dir*(r-13.)-dir.orthogonal()*6.]),accent)
		draw_circle(c,4.,accent,true,-1.,true)
		_focus_ring()

class Meter extends InputInstrument:
	func _ready()->void:
		super._ready()
		custom_minimum_size=Vector2(208,64)
		tooltip_text="Set actual launch power: click or drag the segmented meter. Arrow keys adjust the exact tire power step. Launch and time-release stay separate."
	func meter_geometry()->Rect2:
		return Rect2(7.,size.y*.5-14.,maxf(1.,size.x-14.),28.)
	func choose(point:Vector2)->void:
		var r:=meter_geometry()
		write_fraction((point.x-r.position.x)/r.size.x)
	func _draw()->void:
		if not is_instance_valid(source):return
		var bar:=meter_geometry()
		draw_rect(bar.grow(3.),CareerLaunchInstrument.INK,true)
		var n:=18
		for i in n:
			var f:=float(i)/float(n)
			var col:=CareerLaunchInstrument.AZURE.lerp(CareerLaunchInstrument.AMBER,smoothstep(.35,1.,f)) if enabled else CareerLaunchInstrument.MUTED
			var occupied:=clampf(fraction()*n-float(i),0.,1.)
			var cell:=Rect2(Vector2(bar.position.x+f*bar.size.x+1.,bar.position.y+2.),Vector2(maxf(1.,bar.size.x/float(n)-2.),bar.size.y-4.))
			draw_rect(cell,Color("#2b3c48"),true)
			if occupied>0.:draw_rect(Rect2(cell.position,Vector2(cell.size.x*occupied,cell.size.y)),col,true)
		var x:=bar.position.x+bar.size.x*fraction()
		draw_colored_polygon(PackedVector2Array([Vector2(x-5.,bar.position.y-7.),Vector2(x+5.,bar.position.y-7.),Vector2(x,bar.position.y-1.)]),CareerLaunchInstrument.CREAM)
		for i in 5:
			var t:=bar.position.x+bar.size.x*float(i)/4.
			draw_line(Vector2(t,bar.end.y+2.),Vector2(t,bar.end.y+7.),CareerLaunchInstrument.MUTED,1.,true)
		_focus_ring()

func _label(words:String,px:int,color:Color)->Label:
	var label:=Label.new()
	label.text=words
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",color)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	return label

func configure(aim_source:HSlider,power_source:HSlider)->void:
	name="CareerLaunchInstrument"
	add_theme_constant_override("separation",12)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var left:=VBoxContainer.new()
	left.add_theme_constant_override("separation",2)
	left.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(left)
	heading=_label("DIRECTION",18,AZURE);left.add_child(heading)
	angle=Dial.new();angle.name="RealCareerAimDial";angle.source=aim_source;left.add_child(angle)
	var right:=VBoxContainer.new()
	right.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	right.mouse_filter=Control.MOUSE_FILTER_IGNORE
	right.add_theme_constant_override("separation",2)
	add_child(right)
	energy=_label("LAUNCH POWER",18,CREAM);right.add_child(energy)
	power=Meter.new();power.name="RealCareerPowerMeter";power.source=power_source
	power.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	right.add_child(power)
	var range_label:=_label("",13,MUTED);range_label.name="ExactPowerRange";right.add_child(range_label)

func synchronize(radial:bool,power_text:String,ready:bool)->void:
	if not is_instance_valid(angle) or not is_instance_valid(power):return
	angle.radial=radial
	angle.sync_available(ready)
	power.sync_available(ready)
	var value:=float(angle.source.value)
	heading.text=("COMPASS   %05.1f°"%fposmod(value,360.)) if radial else ("AIM   %+.1f°"%value)
	energy.text=power_text
	var range_label:Label=power.get_parent().get_node("ExactPowerRange")
	range_label.text="%.1f  MIN     /     MAX  %.1f  m/s"%[power.source.min_value,power.source.max_value]
	angle.queue_redraw()
	power.queue_redraw()
