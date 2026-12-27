class_name EverestTelemetryHUD
extends CanvasLayer
## Optional standalone panel, clipped to real telemetry. No gameplay state writes.
var panel:PanelContainer
var title:Label
var numbers:Label
var motion:Label
var status:Label
var bottom_reserve:=0.0
const BOTTOM_MARGIN:=24.0
const BASE_HEIGHT:=126.0
func _ready() -> void:
	layer=10
	panel=PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	panel.offset_left=24
	panel.offset_right=410
	panel.offset_top=-150
	panel.offset_bottom=-24
	# A growing translated/status label must grow up, never off-screen.
	panel.grow_vertical=Control.GROW_DIRECTION_BEGIN
	panel.grow_horizontal=Control.GROW_DIRECTION_END
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("#101b28d9")
	style.border_color=Color("#789ab4")
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_left=15
	style.content_margin_right=15
	style.content_margin_top=10
	style.content_margin_bottom=10
	panel.add_theme_stylebox_override("panel",style)
	add_child(panel)
	var col:=VBoxContainer.new()
	col.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_child(col)
	title=_label(col,16,Color("#a8e8ff"))
	numbers=_label(col,22,Color.WHITE)
	motion=_label(col,16,Color("#e2e8ef"))
	status=_label(col,15,Color("#ffce88"))
	panel.minimum_size_changed.connect(_layout_bottom,CONNECT_DEFERRED)
	call_deferred("_layout_bottom")
func _label(parent:Control,size:int,tint:Color) -> Label:
	var item:=Label.new()
	item.add_theme_font_size_override("font_size",size)
	item.add_theme_color_override("font_color",tint)
	item.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)
	return item
func refresh(d:Dictionary) -> void:
	if not is_instance_valid(panel):return
	title.text="EVEREST  /  "+str(d.get("camera","SUMMIT"))
	numbers.text="ALT  %s m   ↓ %s m"%[str(roundi(d.get("altitude_m",0.0))),str(roundi(d.get("drop_m",0.0)))]
	motion.text="%d km/h   ·   %d RPM   ·   %.2f km PATH"%[roundi(d.get("speed_kmh",0.0)),roundi(d.get("spin_rpm",0.0)),d.get("path_m",0.0)/1000.0]
	status.text="AIR  %.1fs   ·   CLEARANCE %dm   ·   SLABS %d"%[d.get("airtime_s",0.0),roundi(d.get("clearance_m",0.0)),int(d.get("slab_releases",0))]

# Keep telemetry above the actual measured launch panel, not at a fixed
# overlapping location. Running view restores the original bottom location.
func reserve_bottom(height:float)->void:
	if not is_instance_valid(panel):return
	bottom_reserve=maxf(0.0,height)
	_layout_bottom()

func _layout_bottom()->void:
	if not is_instance_valid(panel):return
	var minimum:=panel.get_combined_minimum_size()
	var edge:=-BOTTOM_MARGIN-bottom_reserve
	panel.offset_bottom=edge
	panel.offset_top=edge-maxf(BASE_HEIGHT,minimum.y)
