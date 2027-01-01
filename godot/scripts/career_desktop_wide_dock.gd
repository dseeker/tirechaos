class_name CareerDesktopWideDock
extends RefCounted
## Optional wide desktop READY composition only. Every interactive control
## remains the original engine node, signal and authoritative Range owner.
const ID:=&"career_desktop_compact_dock_review"
var active:=false
var primary:HBoxContainer
var actions:HBoxContainer
var moved:Array[Dictionary]=[]
var minima:Dictionary={}
var original:Dictionary={}
var target_px:=-1.0

static func physical_scale(view:Vector2,window:Vector2)->float:
	return minf(window.x/maxf(1.,view.x),window.y/maxf(1.,view.y))
static func eligible(view:Vector2,window:Vector2)->bool:
	return view.x>=1280. and view.y>=800. and view.x/view.y>=1.55 and window.x>=1024. and window.y>=640. and physical_scale(view,window)>=.72
static func physical_target_logical(view:Vector2,window:Vector2)->float:
	return maxf(44.,ceilf(44./maxf(.01,physical_scale(view,window))))
static func wanted(ready:bool,view:Vector2,window:Vector2)->bool:
	return ready and not OS.has_feature("web") and not OS.has_feature("mobile") and eligible(view,window) and ExperimentalFeatures.runtime_requested(ID) and ExperimentalFeatures.unavailable_reason(ID).is_empty()

func _store_min(control:Control)->void:
	var id:=control.get_instance_id()
	if not minima.has(id):minima[id]={"control":control,"size":control.custom_minimum_size}
func _size_targets(owner:Control,view:Vector2,window:Vector2)->void:
	var wanted_px:=physical_target_logical(view,window)
	if is_equal_approx(wanted_px,target_px):return
	target_px=wanted_px
	for entry in minima.values():
		var c:Control=entry.control
		if not is_instance_valid(c):continue
		var m:Vector2=entry.size
		if c==owner.angle:c.custom_minimum_size=Vector2(maxf(132.,m.x-10.),maxf(52.,target_px))
		elif c==owner.power:c.custom_minimum_size=Vector2(maxf(184.,m.x-24.),maxf(52.,target_px))
		else:c.custom_minimum_size=Vector2(m.x,maxf(m.y,target_px))

func update(owner:Control,panel:PanelContainer,ready:bool,view:Vector2,window:Vector2)->void:
	var want:=wanted(ready,view,window)
	if want==active:
		if active:
			_size_targets(owner,view,window)
			panel.offset_top=-(floorf(view.y*.18)+18.)
		return
	var focus:=owner.get_viewport().gui_get_focus_owner()
	if want:
		# Narrow/touch owner must already be restored. Never move controls
		# while the other existing layout controls their parent or minimum.
		if owner.compact_layout_active:return
		actions=owner.original_actions as HBoxContainer
		if not is_instance_valid(actions) or not actions.visible:return
		for c in owner.primary_buttons:
			if is_instance_valid(c) and c.visible and c.get_parent() is HBoxContainer and c.get_parent()!=owner:
				primary=c.get_parent() as HBoxContainer;break
		if not is_instance_valid(primary):return
		var range_label:Label=owner.power.get_parent().get_node("ExactPowerRange")
		var style:=panel.get_theme_stylebox("panel")
		original={"primary_visible":primary.visible,"range_visible":range_label.visible,"hint_visible":owner.layout_hint.visible,"help_text":owner.layout_help.text,"help_tooltip":owner.layout_help.tooltip_text,"help_font":owner.layout_help.get_theme_font_size("font_size"),"help_font_override":owner.layout_help.has_theme_font_size_override("font_size"),"heading_font":owner.heading.get_theme_font_size("font_size"),"energy_font":owner.energy.get_theme_font_size("font_size"),"separator":owner.layout_column.get_theme_constant("separation"),"separator_override":owner.layout_column.has_theme_constant_override("separation"),"style":style,"style_override":panel.has_theme_stylebox_override("panel"),"offset_top":panel.offset_top}
		moved.clear();minima.clear()
		_store_min(owner.angle);_store_min(owner.power)
		for c in owner.get_children():
			if c is BaseButton:_store_min(c)
		for c in owner.primary_buttons:
			# Actual READY original row has the tire dropdown, Garage and
			# Modes. Launch is already under the instrument; result actions
			# remain in their original row, still hidden until RESULTS.
			if is_instance_valid(c) and c.get_parent()==primary and c.visible:
				moved.append({"control":c,"index":c.get_index()})
				_store_min(c)
		for c in actions.get_children():
			if c is BaseButton and c.visible:_store_min(c)
		for i in moved.size():
			var c:Control=moved[i].control
			c.reparent(actions,false);actions.move_child(c,i)
		# Do not hide a new/unknown primary action by accident.
		var remaining:=false
		for c in primary.get_children():
			if c is Control and c.visible:remaining=true
		if remaining:
			for entry in moved:
				var c:Control=entry.control;c.reparent(primary,false);primary.move_child(c,mini(int(entry.index),primary.get_child_count()-1))
			moved.clear();minima.clear();original.clear();return
		primary.hide()
		owner.heading.add_theme_font_size_override("font_size",14)
		owner.energy.add_theme_font_size_override("font_size",14)
		range_label.hide();owner.layout_hint.hide()
		owner.layout_column.add_theme_constant_override("separation",1)
		owner.layout_help.add_theme_font_size_override("font_size",13)
		owner.layout_help.text="SPACE Launch  ·  C Camera  ·  T Timing  ·  P Pause"
		if CareerNavigationClarity.enabled():owner.layout_help.text+="  ·  G Garage  ·  F8 Menu"
		owner.layout_help.tooltip_text=original.help_tooltip if not str(original.help_tooltip).is_empty() else original.help_text
		if style is StyleBoxFlat:
			var compact:=style.duplicate() as StyleBoxFlat
			compact.content_margin_top=3.;compact.content_margin_bottom=3.
			compact.bg_color.a=minf(compact.bg_color.a,.70)
			panel.add_theme_stylebox_override("panel",compact)
		active=true
		_size_targets(owner,view,window)
		panel.offset_top=-(floorf(view.y*.18)+18.)
	else:
		active=false
		for entry in moved:
			var c:Control=entry.control
			if is_instance_valid(c) and is_instance_valid(primary):
				c.reparent(primary,false);primary.move_child(c,mini(int(entry.index),primary.get_child_count()-1))
		for entry in minima.values():
			var c:Control=entry.control
			if is_instance_valid(c):c.custom_minimum_size=entry.size
		var range_label:Label=owner.power.get_parent().get_node("ExactPowerRange")
		primary.visible=original.primary_visible;range_label.visible=original.range_visible;owner.layout_hint.visible=original.hint_visible
		owner.heading.add_theme_font_size_override("font_size",original.heading_font)
		owner.energy.add_theme_font_size_override("font_size",original.energy_font)
		owner.layout_help.text=original.help_text;owner.layout_help.tooltip_text=original.help_tooltip
		if original.help_font_override:owner.layout_help.add_theme_font_size_override("font_size",original.help_font)
		else:owner.layout_help.remove_theme_font_size_override("font_size")
		if original.separator_override:owner.layout_column.add_theme_constant_override("separation",original.separator)
		else:owner.layout_column.remove_theme_constant_override("separation")
		if original.style_override:panel.add_theme_stylebox_override("panel",original.style)
		else:panel.remove_theme_stylebox_override("panel")
		panel.offset_top=original.offset_top
		target_px=-1.;moved.clear();minima.clear();original.clear()
	if is_instance_valid(focus) and focus.is_visible_in_tree():focus.grab_focus()
