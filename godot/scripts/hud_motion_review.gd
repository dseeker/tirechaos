class_name HUDMotionReview
extends RefCounted
## Explicit visual-only native / Web review. No save flags, score or input
## changes. Web URL opt-in is read-only and the original remains default.
const FLAG:="--hud-motion-review"
const NEGATIVE:="--no-hud-motion-review"
const QUERY:="hud-motion-review"
const ACCENT:=Color("#ff8b49")
const CYAN:=Color("#62e3ed")
const PANEL:=Color(0.035,0.060,0.087,0.74)
static var _cached_theme:Theme
static var _web_opt_in:=-1

static func active()->bool:
	var args:=OS.get_cmdline_user_args()
	if NEGATIVE in args:return false
	if FLAG in args:return true
	if OS.has_feature("web"):
		if _web_opt_in<0:_web_opt_in=int(bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('hud-motion-review') === '1'")))
		return _web_opt_in==1
	return false

static func reduced(owner:Node)->bool:
	var p:=owner.get_node_or_null("/root/PlayerSettings")
	return is_instance_valid(p) and bool(p.values.get("reduce_motion",false))

static func panel_style(accent:Color=ACCENT,opacity:float=.74)->StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color=Color(PANEL.r,PANEL.g,PANEL.b,opacity)
	style.border_color=Color(accent.r,accent.g,accent.b,.55)
	style.border_width_top=2
	style.set_corner_radius_all(7)
	style.content_margin_left=12
	style.content_margin_right=12
	style.content_margin_top=7
	style.content_margin_bottom=7
	return style

static func _button_style(bg:Color,edge:Color)->StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color=bg
	style.border_color=edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.content_margin_left=10
	style.content_margin_right=10
	style.content_margin_top=6
	style.content_margin_bottom=6
	return style

static func _track(color:Color)->StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color=color
	style.set_corner_radius_all(3)
	style.content_margin_top=3
	style.content_margin_bottom=3
	return style

static func _thumb(col:Color)->ImageTexture:
	# Local custom vector-like thumb raster, no external art or font.
	const N:=24
	var image:=Image.create(N,N,false,Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var r:=Vector2(x-(N-1)*.5,y-(N-1)*.5).length()
			var opacity:=1.0-smoothstep(8.9,10.6,r)
			var c:=col.lerp(Color.WHITE,smoothstep(6.6,8.9,r)*.64)
			c.a=opacity
			image.set_pixel(x,y,c)
	return ImageTexture.create_from_image(image)

static func control_theme()->Theme:
	if _cached_theme:return _cached_theme
	var t:=Theme.new()
	var dark:=Color("#172937")
	for type in ["Button","OptionButton"]:
		t.set_stylebox("normal",type,_button_style(dark,Color("#415669")))
		t.set_stylebox("hover",type,_button_style(Color("#294458"),CYAN))
		t.set_stylebox("pressed",type,_button_style(Color("#405272"),ACCENT))
		t.set_stylebox("disabled",type,_button_style(Color("#182634"),Color("#344654")))
		var focus:=_button_style(Color(0,0,0,0),CYAN);focus.set_border_width_all(2)
		t.set_stylebox("focus",type,focus)
		t.set_color("font_color",type,Color("#f0f8ff"))
		t.set_color("font_hover_color",type,Color.WHITE)
		t.set_color("font_disabled_color",type,Color("#8495a4"))
		t.set_font_size("font_size",type,16)
	t.set_stylebox("slider","HSlider",_track(Color("#314858")))
	t.set_stylebox("grabber_area","HSlider",_track(ACCENT))
	t.set_stylebox("grabber_area_highlight","HSlider",_track(CYAN))
	t.set_icon("grabber","HSlider",_thumb(ACCENT))
	t.set_icon("grabber_highlight","HSlider",_thumb(CYAN))
	t.set_icon("grabber_disabled","HSlider",_thumb(Color("#6d7f8e")))
	_cached_theme=t
	return t

static func decorate_slider(slider:HSlider,caption_color:Color)->void:
	# Keep the real focus, hitbox, value range, and existing pressed/changed
	# signals. Only the visual track and caption are replaced.
	slider.add_theme_stylebox_override("grabber_area",_track(caption_color))
	slider.add_theme_stylebox_override("grabber_area_highlight",_track(caption_color.lightened(.20)))
	var parent:=slider.get_parent()
	if parent and parent.get_child_count()>0 and parent.get_child(0) is Label:
		var caption:Label=parent.get_child(0)
		caption.add_theme_color_override("font_color",caption_color)
		caption.add_theme_constant_override("outline_size",2)

static func phase_fade(owner:Node,control:Control,previous:Tween)->Tween:
	if previous:previous.kill()
	if not is_instance_valid(control):return null
	control.modulate.a=1.0
	if reduced(owner):return null
	# Only opacity transitions. No layout visibility, focus, input or
	# game-state callbacks are delayed by this presentation tween.
	control.modulate.a=.71
	var animation:=control.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	animation.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	animation.set_ignore_time_scale(true)
	animation.tween_property(control,"modulate:a",1.0,.22)
	return animation
