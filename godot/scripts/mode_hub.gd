class_name TireModeHub
extends ColorRect

# Integrated mode launcher. The campaign remains the main scene and the
# scene file check keeps iterative development builds safe.
const MODES=[
	["01","DESCENT","THE WORLD TOUR","Six increasingly extreme mountains. Earn tires, chase scores and master your line.","res://scenes/descent.tscn","#76d1a5"],
	["02","AVALANCHE","TIRE STORM","Plan the launch grid, unleash hundreds of tires and trigger chain reactions.","res://scenes/avalanche.tscn","#ff8b45"],
	["03","BOWLING","PRECISION IMPACT","Three racks of ten pins. Strike, spare and master moving targets.","res://scenes/tire_bowling.tscn","#f2ca78"],
	["04","CURLING","ICE TACTICS","Two-player tactical shots. Block, displace and own the centre.","res://scenes/tire_curling.tscn","#7fd0ef"],
	["05","CREATOR","CHAOS SANDBOX","Shape a hill, place targets and create your own challenge.","res://scenes/chaos_creator.tscn","#cc9ce7"],
	["06","TUTORIAL","THE TIRE LAB","Learn the launch controls and inspect the physical tire.","res://scenes/tire_lab.tscn","#b3bec8"],
	["07","DIZZY DERBY","DUMMY TUMBLE","Transparent tire, articulated foam passenger and spin challenges.","res://scenes/dizzy_derby.tscn","#ffb984"],
	["08","RING TOSS","EXTREME PRECISION","Loft a genuinely hollow carcass over a moving, smaller target.","res://scenes/ring_toss.tscn","#5fd3ec"],
	["09","TIRE GOLF","THE 18-HOLE TOUR","Aim for the green in minimum shots; manage bunkers and par.","res://scenes/tire_golf.tscn","#79d9a1"],
	["10","AVALANCHE ARTIST","ONE-TIRE DOMINO EFFECT","Start physical chains and maximize cascading destruction.","res://scenes/avalanche_artist.tscn","#f2c46b"],
	["11","SPEED DEMON","CHECKPOINT TIME TRIAL","Narrow downhill courses, ordered gates and local time records.","res://scenes/speed_demon.tscn","#e18ce2"]
]
var game: Node3D
var external_choose:Callable
var external_close:Callable
var display_font:Font=preload("res://assets/fonts/BebasNeue-Regular.ttf")
var cards:Array[Button]=[]

func _ready() -> void:
	color=Color(0.018,0.035,0.045,0.94)
	mouse_filter=Control.MOUSE_FILTER_STOP
	var margin:=MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right"]: margin.add_theme_constant_override("margin_"+edge,54)
	for edge in ["top","bottom"]: margin.add_theme_constant_override("margin_"+edge,32)
	add_child(margin)
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation",18)
	margin.add_child(column)
	var bar:=HBoxContainer.new()
	column.add_child(bar)
	var title:=_label("TIRE CHAOS  /  THE EXPERIENCE",46,Color("#f3f5ec"),true)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.add_child(title)
	var back:=Button.new()
	back.text="RETURN  [Esc]"
	back.custom_minimum_size=Vector2(146,46)
	_skin(back,Color("#80d4be"),false)
	back.pressed.connect(func():
		if external_close.is_valid():external_close.call()
		else:hide())
	bar.add_child(back)
	column.add_child(_label("CHOOSE YOUR NEXT CHALLENGE",19,Color("#fea86b"),true))
	var scroll:=ScrollContainer.new()
	scroll.follow_focus=true
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	var grid:=GridContainer.new()
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.columns=3
	grid.size_flags_vertical=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",15)
	grid.add_theme_constant_override("v_separation",15)
	scroll.add_child(grid)
	for mode in MODES:
		var b:=Button.new()
		var accent:=Color(mode[5])
		var available:bool=ResourceLoader.exists(mode[4])
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.size_flags_vertical=Control.SIZE_EXPAND_FILL
		b.custom_minimum_size=Vector2(200,146)
		b.disabled=not available
		_skin(b,accent,true)
		var text:=VBoxContainer.new()
		text.mouse_filter=Control.MOUSE_FILTER_IGNORE
		text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		text.offset_left=18; text.offset_right=-18
		text.offset_top=10; text.offset_bottom=-10
		b.add_child(text)
		text.add_child(_label(mode[0]+"  /  "+mode[2],18,accent,true))
		text.add_child(_label(mode[1],40,Color("#f1f5ee"),true))
		var desc:=_label(mode[3],15,Color("#b2c2bf"))
		desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		desc.size_flags_vertical=Control.SIZE_EXPAND_FILL
		text.add_child(desc)
		text.add_child(_label("ENTER  ▶" if available else "IN DEVELOPMENT",15,accent,true))
		b.pressed.connect(func(): choose(mode[4]))
		grid.add_child(b)
		cards.append(b)
	column.add_child(_label("DESKTOP EDITION   ·   JOLT PHYSICS   ·   F8 MODE HUB   ·   F12 SETTINGS   ·   SCROLL FOR ALL 11 MODES",14,Color("#849a99")))
	hide()

func toggle() -> void:
	visible=not visible

func choose(path:String) -> void:
	if not ResourceLoader.exists(path): return
	if external_choose.is_valid():
		external_choose.call(path)
		return
	if path=="res://scenes/descent.tscn" and game!=null:
		hide()
		return
	Engine.time_scale=1.0
	get_tree().change_scene_to_file(path)

func _label(s:String,pts:int,col:Color,display:=false) -> Label:
	var label:=Label.new()
	label.text=s
	label.add_theme_font_size_override("font_size",pts)
	label.add_theme_color_override("font_color",col)
	if display: label.add_theme_font_override("font",display_font)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return label

func _skin(button:Button,accent:Color,is_card:bool) -> void:
	for state in ["normal","hover","pressed","disabled","focus"]:
		var box:=StyleBoxFlat.new()
		box.bg_color=Color("#162a30") if state not in ["hover","pressed"] else Color("#294249")
		if state=="disabled": box.bg_color=Color("#101b20")
		box.border_color=accent if state in ["hover","focus"] else accent.darkened(0.55)
		box.set_border_width_all(1)
		box.border_width_left=4 if is_card else 1
		box.set_corner_radius_all(8)
		if is_card: box.shadow_color=Color(0,0,0,0.35); box.shadow_size=6
		button.add_theme_stylebox_override(state,box)
