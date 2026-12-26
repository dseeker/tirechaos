class_name FreeExplorePanel
extends ColorRect
## Shared responsive native/Web map planner. No second 3D world or live
## SubViewport; all preview pixels are a coarse height sampling of actual map.
var game:Node3D
var map:FreeExploreMap
var stage_picker:OptionButton
var tire_picker:OptionButton
var status:Label
var coordinates:Label
var zoom_slider:HSlider
var x_spin:SpinBox
var z_spin:SpinBox
var confirm_button:Button
var cancel_button:Button
var stage_button:Button
var toolbar:Button
var busy:=false
var updating:=false
var heading_font:Font=preload("res://assets/fonts/BebasNeue-Regular.ttf")
const WHITE=Color("#e9f1ed")
const COPPER=Color("#efb77d")
const MINT=Color("#a6dac2")

static func attach(owner:Node3D)->FreeExplorePanel:
	var layer:=CanvasLayer.new();layer.layer=88;owner.add_child(layer)
	var panel:=FreeExplorePanel.new();panel.game=owner;layer.add_child(panel);panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.toolbar=panel.button("EXPLORE MAP  [F7]",true);layer.add_child(panel.toolbar)
	panel.toolbar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.toolbar.offset_left=-105;panel.toolbar.offset_right=105;panel.toolbar.offset_top=166;panel.toolbar.offset_bottom=208
	panel.toolbar.pressed.connect(panel.open)
	return panel
func label(text:String,sz:int,color_t:=WHITE)->Label:
	var l:=Label.new();l.text=text;l.add_theme_font_size_override("font_size",sz);l.add_theme_color_override("font_color",color_t);return l
func button(text:String,primary:=false)->Button:
	var b:=Button.new();b.text=text;b.custom_minimum_size=Vector2(0,42);b.add_theme_font_override("font",heading_font);b.add_theme_font_size_override("font_size",22)
	for state in ["normal","hover","pressed","focus","disabled"]:
		var box:=StyleBoxFlat.new();box.bg_color=Color("#22343f") if state in ["normal","disabled"] else Color("#354e55");box.border_color=COPPER if primary else Color("#4c6871");box.set_border_width_all(1);box.set_corner_radius_all(7)
		if state=="disabled":box.bg_color=Color("#19232c");box.border_color=Color("#344149")
		b.add_theme_stylebox_override(state,box)
	return b
func _ready()->void:
	color=Color("#101c24");mouse_filter=Control.MOUSE_FILTER_STOP
	var margin:=MarginContainer.new();add_child(margin);margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["top","bottom","left","right"]:margin.add_theme_constant_override("margin_"+edge,28)
	var outer:=VBoxContainer.new();margin.add_child(outer);outer.add_theme_constant_override("separation",10)
	var header:=HBoxContainer.new();outer.add_child(header)
	var title:=label("FREE EXPLORATION  /  THE MOUNTAIN ATLAS",36,COPPER);title.add_theme_font_override("font",heading_font);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;header.add_child(title)
	cancel_button=button("RETURN WITHOUT MOVING  [ESC]");header.add_child(cancel_button);cancel_button.pressed.connect(close)
	outer.add_child(label("Every mountain and tire is available here. No career score, medal, unlock or ability is earned. Set a launch point before releasing.",17,MINT))
	var line:=HSeparator.new();outer.add_child(line)
	var body:=HBoxContainer.new();body.size_flags_vertical=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",24);outer.add_child(body)
	var left:=VBoxContainer.new();left.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_child(left)
	var legend:=HBoxContainer.new();left.add_child(legend);var n:=label("N ↑   /   PHYSICAL MAP",18,COPPER);n.size_flags_horizontal=Control.SIZE_EXPAND_FILL;legend.add_child(n)
	coordinates=label("",16,MINT);legend.add_child(coordinates)
	map=FreeExploreMap.new();map.size_flags_vertical=Control.SIZE_EXPAND_FILL;map.size_flags_horizontal=Control.SIZE_EXPAND_FILL;map.custom_minimum_size=Vector2(200,150);map.mouse_filter=Control.MOUSE_FILTER_STOP;left.add_child(map);map.point_selected.connect(_picked)
	var zoom_row:=HBoxContainer.new();left.add_child(zoom_row);zoom_row.add_child(label("MAP ZOOM",16,MINT));zoom_slider=HSlider.new();zoom_slider.min_value=1.;zoom_slider.max_value=16.;zoom_slider.step=1.;zoom_slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL;zoom_slider.value_changed.connect(func(v):map.set_zoom(v));zoom_row.add_child(zoom_slider)
	var fit:=button("FULL MAP");fit.pressed.connect(func():zoom_slider.value=1.);zoom_row.add_child(fit)
	var right:=VBoxContainer.new();right.custom_minimum_size.x=390;right.add_theme_constant_override("separation",8);body.add_child(right)
	right.add_child(label("01  /  MOUNTAIN",19,COPPER));stage_picker=OptionButton.new();stage_picker.custom_minimum_size.y=44;right.add_child(stage_picker)
	for name_text in CareerProgress.STAGE_NAMES:stage_picker.add_item(name_text)
	stage_picker.item_selected.connect(_stage_selection)
	stage_button=button("LOAD SELECTED MOUNTAIN  →",true);right.add_child(stage_button);stage_button.pressed.connect(_switch_stage)
	right.add_child(HSeparator.new());right.add_child(label("02  /  TIRE",19,COPPER));tire_picker=OptionButton.new();tire_picker.custom_minimum_size.y=44;right.add_child(tire_picker)
	for i in CareerProgress.TIRE_IDS.size():tire_picker.add_item(CareerProgress.TIRE_LABELS[i]);tire_picker.set_item_metadata(i,CareerProgress.TIRE_IDS[i])
	tire_picker.item_selected.connect(func(_i):_describe())
	right.add_child(HSeparator.new());right.add_child(label("03  /  PRECISE LAUNCH COORDINATES",19,COPPER))
	for axis in ["EAST  X  (m)","SOUTH  Z  (m)"]:
		var row:=HBoxContainer.new();right.add_child(row);var t:=label(axis,16,MINT);t.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(t)
		var spin:=SpinBox.new();spin.step=1.;spin.custom_minimum_size=Vector2(160,38);row.add_child(spin);spin.value_changed.connect(_spin_changed)
		if x_spin==null:x_spin=spin
		else:z_spin=spin
	status=label("",17,WHITE);status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;status.custom_minimum_size.y=92;right.add_child(status)
	var spacer:=Control.new();spacer.size_flags_vertical=Control.SIZE_EXPAND_FILL;right.add_child(spacer)
	confirm_button=button("CONFIRM GROUND PLACEMENT  →",true);confirm_button.pressed.connect(_confirm);right.add_child(confirm_button)
	var hint:=label("After confirming, adjust the heading and launch power in the normal controls. Arrow keys/D-pad nudge the marker. Green ring: current tire. Copper cross: proposed position.",15,MINT);hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;right.add_child(hint)
	hide()
func _process(_delta:float)->void:
	if is_instance_valid(toolbar):toolbar.visible=not visible and game.get("state")=="READY"
func open()->void:
	if not is_inside_tree() or busy or not is_instance_valid(game) or not game.is_inside_tree() or game.get("state")!="READY":return
	var p:Vector3=game.tire.position
	stage_picker.select(int(game.call("explore_stage_index")));stage_button.disabled=true
	tire_picker.select(CareerProgress.TIRE_IDS.find(game.career.selected_id))
	map.configure(game.world,Vector2(p.x,p.z));zoom_slider.set_value_no_signal(1.)
	var b:=map.full_bounds;updating=true;x_spin.min_value=b.position.x;x_spin.max_value=b.end.x;z_spin.min_value=b.position.y;z_spin.max_value=b.end.y;updating=false
	_picked(map.selected);show()
	if map.is_inside_tree():map.grab_focus()
func _stage_selection(i:int)->void:stage_button.disabled=busy or i==int(game.call("explore_stage_index"))
func close()->void:
	if not busy:hide()
func _picked(p:Vector2)->void:
	updating=true;x_spin.set_value_no_signal(p.x);z_spin.set_value_no_signal(p.y);updating=false;_describe()
func _spin_changed(_v:float)->void:
	if updating or not is_instance_valid(map.world):return
	map.selected=Vector2(x_spin.value,z_spin.value);map.queue_redraw();_describe()
func _describe()->void:
	if not is_instance_valid(map.world) or tire_picker.selected<0:return
	var p:=map.selected;var spec:=CareerTireArt.lookup(CareerProgress.TIRE_IDS[tire_picker.selected]);var reason:=FreeExplorePlacement.unsafe(map.world,p,spec)
	var h:=FreeExplorePlacement.ground(map.world,p) if p.is_finite() else 0.
	coordinates.text="%.0f × %.0f m  •  %d m%s" % [map.full_bounds.size.x,map.full_bounds.size.y,roundi(FreeExplorePlacement.altitude(map.world,h))," altitude" if map.world.has_method("altitude_m") else " relative elevation"]
	status.text=("READY TO CHECK GROUND\nSelected X %.1f m, Z %.1f m. Exact collision and tire clearance will be checked on confirmation."%[p.x,p.y]) if reason.is_empty() else reason
	status.add_theme_color_override("font_color",MINT if reason.is_empty() else Color("#ffb0a1"));confirm_button.disabled=busy or not reason.is_empty()
func _switch_stage()->void:
	if busy or game.get("state")=="RUNNING":return
	var target:=stage_picker.selected;hide();game.call("explore_switch_stage",target)
func _confirm()->void:
	if busy or game.get("state")!="READY":return
	busy=true;confirm_button.disabled=true;cancel_button.disabled=true;stage_button.disabled=true;tire_picker.disabled=true;stage_picker.disabled=true;x_spin.editable=false;z_spin.editable=false;status.text="Checking actual physical ground and tire clearance…"
	var result:Dictionary=await game.call("explore_place",map.selected,CareerProgress.TIRE_IDS[tire_picker.selected])
	busy=false;cancel_button.disabled=false;tire_picker.disabled=false;stage_picker.disabled=false;x_spin.editable=true;z_spin.editable=true;_stage_selection(stage_picker.selected)
	if bool(result.get("ok",false)):hide()
	else:status.text=str(result.get("reason","Unable to place tire here."));status.add_theme_color_override("font_color",Color("#ffb0a1"));confirm_button.disabled=false
