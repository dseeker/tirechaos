extends RefCounted
## Compact optional existing geographic Free Exploration status cue. No
## hit/score/route changes and no modal or input ownership.
static func create()->Label:
	if not ExperimentalFeatures.runtime_requested(&"geographic_branch_ring_routes") or not ExperimentalFeatures.unavailable_reason(&"geographic_branch_ring_routes").is_empty():return null
	var l:=Label.new();l.name="GeographicOptionalRouteCue"
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE;l.focus_mode=Control.FOCUS_NONE
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size",16)
	l.add_theme_color_override("font_color",Color("#f4cd82"))
	l.add_theme_constant_override("outline_size",5)
	l.add_theme_color_override("font_outline_color",Color.BLACK)
	l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	l.hide()
	return l

static func text_for(route:Node,exploring:bool,panel:Control,state:String)->String:
	if not exploring or not is_instance_valid(route) or state not in ["READY","RUNNING"] or (is_instance_valid(panel) and panel.visible):return ""
	if not bool(route.get("branch_routes")):return ""
	var plan:Dictionary=route.get("plan")
	if plan.get("branch_ground",[]).is_empty():return ""
	var source_status:String=route.call("status")
	return "OPTIONAL  "+source_status.replace(" / ","  ·  ") if not source_status.is_empty() else ""

static func update(label:Label,route:Node,exploring:bool,panel:Control,state:String)->void:
	if not is_instance_valid(label):return
	var cue:=text_for(route,exploring,panel,state)
	if label.text!=cue:label.text=cue
	label.visible=not cue.is_empty()

static func position_below(label:Label,base:Label,root_width:float)->void:
	if not is_instance_valid(label) or not is_instance_valid(base) or not label.visible:return
	# Swiss uses the original unanchored top-left status label. Position the
	# small cue under it without changing its text, bounds or hit ownership.
	var desired:=Vector2(base.position.x,base.position.y+maxf(base.size.y,base.get_combined_minimum_size().y)+4.)
	var width:=minf(560.,maxf(120.,root_width-desired.x-20.))
	if not label.position.is_equal_approx(desired):label.position=desired
	if absf(label.size.x-width)>.1:label.size.x=width
	# Reduce stale vertical extent after a wrapped line becomes shorter.
	var height:=label.get_combined_minimum_size().y
	if absf(label.size.y-height)>.1:label.size.y=height
