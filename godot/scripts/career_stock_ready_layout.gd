class_name CareerStockReadyLayout
extends RefCounted
## Reflow existing real stock controls only. Never copy, reconnect or write
## Range values, launch, timing, camera, career profile or solver state.
var applied:=false
var dock:PanelContainer
var column:VBoxContainer
var primary:HBoxContainer
var specials:HBoxContainer
var help:Label
var hint:Label
var short_applied:=false
var original_hint_text:=""
var original_hint_tooltip:=""
var original_column_separation:=0
var original_column_separation_override:=false
var aim:HSlider
var power:HSlider
var launch:Button
var aim_box:Control
var power_box:Control
var compact:HBoxContainer
var compact_special:HFlowContainer
var original_aim_index:=0
var original_power_index:=0
var original_launch_index:=0
var original_launch_vertical:=Control.SIZE_FILL
var original_grow:=Control.GROW_DIRECTION_END
var original_top:=0.
var original_help_wrap:=TextServer.AUTOWRAP_OFF
var original_help_flags:=Control.SIZE_FILL
var original_aim_min:=Vector2.ZERO
var original_power_min:=Vector2.ZERO
var special_children:Array[Control]=[]
var special_minimum:Dictionary={}
func configure(panel:PanelContainer,col:VBoxContainer,line:HBoxContainer,special_row:HBoxContainer,help_label:Label,hint_label:Label,aim_slider:HSlider,power_slider:HSlider,launch_button:Button)->void:
	dock=panel;column=col;primary=line;specials=special_row;help=help_label;hint=hint_label;aim=aim_slider;power=power_slider;launch=launch_button
	aim_box=aim.get_parent();power_box=power.get_parent()
	original_aim_index=aim_box.get_index();original_power_index=power_box.get_index();original_launch_index=launch.get_index()
	original_launch_vertical=launch.size_flags_vertical;original_grow=dock.grow_vertical;original_top=dock.offset_top
	original_help_wrap=help.autowrap_mode;original_help_flags=help.size_flags_horizontal
	original_hint_text=hint.text;original_hint_tooltip=hint.tooltip_text
	original_column_separation=column.get_theme_constant("separation")
	original_column_separation_override=column.has_theme_constant_override("separation")
	original_aim_min=aim.custom_minimum_size;original_power_min=power.custom_minimum_size
	for node in specials.get_children():
		if node is Control:
			special_children.append(node)
			special_minimum[node.get_instance_id()]=node.custom_minimum_size
	compact=HBoxContainer.new();compact.name="StockCompactReadyControls";compact.add_theme_constant_override("separation",10)
	compact.mouse_filter=Control.MOUSE_FILTER_IGNORE
	column.add_child(compact);column.move_child(compact,primary.get_index()+1);compact.hide()
	compact_special=HFlowContainer.new();compact_special.name="StockCompactReadyActions"
	compact_special.add_theme_constant_override("h_separation",8);compact_special.add_theme_constant_override("v_separation",5)
	compact_special.size_flags_horizontal=Control.SIZE_EXPAND_FILL;compact_special.mouse_filter=Control.MOUSE_FILTER_IGNORE
	column.add_child(compact_special);column.move_child(compact_special,specials.get_index()+1);compact_special.hide()
func _short_hints(on:bool)->void:
	if short_applied==on:return
	short_applied=on
	if on:
		# Remove no actual controls. Condense only the duplicate decorative
		# equip caption, keeping both original action/boost key names.
		hint.text="Q ACTION · B BOOST"
		hint.tooltip_text=original_hint_text
		column.add_theme_constant_override("separation",2)
	else:
		hint.text=original_hint_text
		hint.tooltip_text=original_hint_tooltip
		if original_column_separation_override:column.add_theme_constant_override("separation",original_column_separation)
		else:column.remove_theme_constant_override("separation")
func _compact_offset(viewport:Vector2,short:bool)->void:
	# Leave more of the authentic 720×400 upper view clear. Actual
	# container minimum remains authoritative; never squeeze the controls.
	var desired:float=-minf(254.,viewport.y*(.54 if short else .60)+18.)
	if not is_equal_approx(dock.offset_top,desired):dock.offset_top=desired
func update(ready:bool,viewport:Vector2,other_owns_ready:bool)->void:
	var want:=ready and viewport.x<1160. and not other_owns_ready
	var short:=want and viewport.x<780. and viewport.y<440.
	if want==applied:
		_short_hints(short)
		if want:_compact_offset(viewport,short)
		return
	var focus:=dock.get_viewport().gui_get_focus_owner()
	if want:
		power_box.reparent(compact,false);aim_box.reparent(compact,false);launch.reparent(compact,false)
		launch.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		power.custom_minimum_size.y=maxf(44.,original_power_min.y);aim.custom_minimum_size.y=maxf(44.,original_aim_min.y)
		for control in special_children:
			control.reparent(compact_special,false)
			if control is BaseButton:control.custom_minimum_size.y=maxf(44.,control.custom_minimum_size.y)
		specials.hide();compact.show();compact_special.show()
		help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		help.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		dock.grow_vertical=Control.GROW_DIRECTION_BEGIN
		# Container content remains authoritative. Do not shrink any target
		# to fit a nominal panel; actual narrow geometry must pass QA.
		_short_hints(short)
		_compact_offset(viewport,short)
	else:
		_short_hints(false)
		compact.hide();compact_special.hide()
		power_box.reparent(primary,false);primary.move_child(power_box,original_power_index)
		aim_box.reparent(primary,false);primary.move_child(aim_box,original_aim_index)
		launch.reparent(primary,false);primary.move_child(launch,original_launch_index)
		power.custom_minimum_size=original_power_min;aim.custom_minimum_size=original_aim_min
		launch.size_flags_vertical=original_launch_vertical
		for control in special_children:
			control.reparent(specials,false)
			control.custom_minimum_size=special_minimum[control.get_instance_id()]
		specials.show()
		help.autowrap_mode=original_help_wrap;help.size_flags_horizontal=original_help_flags
		dock.grow_vertical=original_grow;dock.offset_top=original_top
	applied=want
	if is_instance_valid(focus) and focus.is_visible_in_tree():focus.grab_focus()
