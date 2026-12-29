class_name TouchFirstControls
extends CanvasLayer
## Session-latched direct screen-touch route. Never converts touch into a
## mouse/key event. Real controls remain the authoritative UI/score callbacks.
const MIN_TARGET:=44.0
const DRAG_THRESHOLD:=12.0
var _target:WeakRef
var _scroll:WeakRef
var _charge:WeakRef
var _finger:=-1
var _origin:=Vector2.ZERO
var _last:=Vector2.ZERO
var _dragged:=false
var _modal:=false
var _old_emulate_mouse:=false
var _old_emulate_touch:=false
var _sheet:ColorRect
var _choice:WeakRef
var _choice_modal:=false
var _choice_scene:WeakRef
var _actions:ColorRect
var _action_toggle:Button
var _registered:=0
var _completed:=0
var _cancelled:=0

func _ready()->void:
	layer=110
	process_mode=Node.PROCESS_MODE_ALWAYS
	_old_emulate_mouse=Input.emulate_mouse_from_touch
	_old_emulate_touch=Input.emulate_touch_from_mouse
	Input.emulate_mouse_from_touch=false
	Input.emulate_touch_from_mouse=false
	get_tree().node_added.connect(_on_node_added)
	get_tree().scene_changed.connect(_boundary)
	get_viewport().size_changed.connect(_boundary)
	_scan(get_tree().root)
	_action_toggle=_sheet_button("TOUCH ACTIONS")
	_action_toggle.name="TouchActionToggle"
	_action_toggle.custom_minimum_size=Vector2(156,MIN_TARGET)
	_action_toggle.pressed.connect(_open_actions)
	add_child(_action_toggle)

func _exit_tree()->void:
	_cancel()
	Input.emulate_mouse_from_touch=_old_emulate_mouse
	Input.emulate_touch_from_mouse=_old_emulate_touch

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT or what==NOTIFICATION_APPLICATION_PAUSED:
		_boundary()

func _on_node_added(node:Node)->void:
	_register.call_deferred(node)

func _scan(node:Node)->void:
	_register(node)
	for child in node.get_children():_scan(child)

func _register(node:Node)->void:
	if not is_instance_valid(node) or not node.is_inside_tree():return
	if not (node is BaseButton or node is Slider or node is LineEdit or node is ScrollContainer):return
	var control:=node as Control
	if control.gui_input.is_connected(_gui.bind(control)):return
	control.gui_input.connect(_gui.bind(control))
	_registered+=1

func _navigation_modal()->bool:
	var nav:Variant=get_parent()
	return bool(nav.menu_open) or bool(nav._other_modal_visible())

func _boundary()->void:
	_cancel()
	_close_choices()
	_close_actions()

func _ref(value:WeakRef)->Variant:
	return value.get_ref() if value!=null else null

func _control()->Control:
	return _ref(_target) as Control

func _valid(control:Control)->bool:
	if not is_instance_valid(control) or not control.is_visible_in_tree() or not control.is_inside_tree():return false
	if control is BaseButton and control.disabled:return false
	if control is Slider and not control.editable:return false
	if control is LineEdit and not control.editable:return false
	return control.mouse_filter!=Control.MOUSE_FILTER_IGNORE

func _find_scroll(control:Control)->ScrollContainer:
	var node:=control.get_parent()
	if control is ScrollContainer:return control
	while node is Control:
		if node is ScrollContainer:return node
		node=node.get_parent()
	return null

func _find_charge(control:Control)->GolfTimingHUD:
	var node:=control.get_parent()
	while node is Control:
		if node is GolfTimingHUD and node.charge_button==control:return node
		node=node.get_parent()
	return null

func _gui(event:InputEvent,control:Control)->void:
	if not event is InputEventScreenTouch or not event.pressed or event.canceled:return
	if _finger>=0:
		control.accept_event();return
	if not _valid(control):return
	if is_instance_valid(_sheet) and not _sheet.is_ancestor_of(control):return
	if is_instance_valid(_actions) and not _actions.is_ancestor_of(control):return
	_target=weakref(control)
	_finger=event.index
	_origin=control.get_global_transform_with_canvas()*event.position
	_last=_origin
	_dragged=false
	_modal=_navigation_modal()
	var scroll:=_find_scroll(control)
	_scroll=weakref(scroll) if is_instance_valid(scroll) else null
	var charge:=_find_charge(control)
	_charge=weakref(charge) if is_instance_valid(charge) else null
	if is_instance_valid(charge):
		control.grab_focus()
		charge._begin_charge()
	elif control is Slider:
		_slider(control,event.position)
	control.accept_event()

func _input(event:InputEvent)->void:
	if _finger<0:return
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):return
	if event.index!=_finger:return
	var control:=_control()
	if not _valid(control) or _modal!=_navigation_modal():
		_cancel()
		get_viewport().set_input_as_handled();return
	var local:Vector2=control.get_global_transform_with_canvas().affine_inverse()*event.position
	if event is InputEventScreenDrag:
		var delta:Vector2=event.position-_last
		_last=event.position
		_dragged=_dragged or event.position.distance_to(_origin)>DRAG_THRESHOLD
		if control is Slider:
			_slider(control,local)
		elif _dragged:
			var charge:=_ref(_charge) as GolfTimingHUD
			if is_instance_valid(charge):charge._cancel_charge()
			var scroll:=_ref(_scroll) as ScrollContainer
			if is_instance_valid(scroll):
				scroll.scroll_vertical-=roundi(delta.y)
				scroll.scroll_horizontal-=roundi(delta.x)
		get_viewport().set_input_as_handled()
		return
	if event.pressed:return
	var was_charge:=_ref(_charge) as GolfTimingHUD
	var commit:bool=not event.canceled and (not _dragged or control is Slider) and Rect2(Vector2.ZERO,control.size).has_point(local)
	_clear_capture()
	get_viewport().set_input_as_handled()
	if not commit:
		if is_instance_valid(was_charge):was_charge._cancel_charge()
		_cancelled+=1
		return
	if is_instance_valid(was_charge):
		was_charge._release_charge()
	elif control is OptionButton:
		_open_choices(control)
	elif control is BaseButton:
		if control.focus_mode!=Control.FOCUS_NONE:control.grab_focus()
		control.press()
	elif control is Slider:
		_slider(control,local)
	elif control is LineEdit:
		control.grab_focus()
	_completed+=1

func _slider(control:Slider,point:Vector2)->void:
	var ratio:=point.x/maxf(1.0,control.size.x)
	if control is VSlider:ratio=1.0-point.y/maxf(1.0,control.size.y)
	control.ratio=clampf(ratio,0.0,1.0)

func _clear_capture()->void:
	_finger=-1
	_target=null
	_scroll=null
	_charge=null
	_dragged=false

func _cancel()->void:
	if _finger<0:return
	var charge:=_ref(_charge) as GolfTimingHUD
	if is_instance_valid(charge):charge._cancel_charge()
	_clear_capture()
	_cancelled+=1

func _process(_delta:float)->void:
	_update_action_toggle()
	if _finger>=0 and (not _valid(_control()) or _modal!=_navigation_modal()):_cancel()
	if is_instance_valid(_sheet):
		var choice:=_ref(_choice) as OptionButton
		if not _valid(choice) or _choice_modal!=_navigation_modal() or _ref(_choice_scene)!=get_tree().current_scene:_close_choices()

func _sheet_button(label:String)->Button:
	var button:=Button.new()
	button.text=label
	button.custom_minimum_size=Vector2(0,MIN_TARGET+8.0)
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size",20)
	return button

func _open_choices(option:OptionButton)->void:
	_close_choices()
	_choice=weakref(option)
	_choice_modal=_navigation_modal()
	_choice_scene=weakref(get_tree().current_scene) if is_instance_valid(get_tree().current_scene) else null
	_sheet=ColorRect.new()
	_sheet.name="TouchChoiceSheet"
	_sheet.color=Color(0.022,0.045,0.055,0.98)
	_sheet.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(_sheet)
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE)
	var margin:=MarginContainer.new()
	margin.add_theme_constant_override("margin_left",24)
	margin.add_theme_constant_override("margin_right",24)
	margin.add_theme_constant_override("margin_top",24)
	margin.add_theme_constant_override("margin_bottom",24)
	_sheet.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col:=VBoxContainer.new()
	margin.add_child(col)
	var title:=Label.new()
	title.text="CHOOSE AN OPTION"
	title.add_theme_font_size_override("font_size",26)
	col.add_child(title)
	var scroller:=ScrollContainer.new()
	scroller.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroller)
	var choices:=VBoxContainer.new()
	choices.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroller.add_child(choices)
	for i in option.item_count:
		if option.is_item_separator(i):
			var separator:=Label.new()
			separator.text=option.get_item_text(i)
			choices.add_child(separator)
			continue
		var row:=_sheet_button(("✓  " if i==option.selected else "")+option.get_item_text(i))
		row.icon=option.get_item_icon(i)
		row.disabled=option.is_item_disabled(i)
		row.pressed.connect(_choose.bind(i))
		choices.add_child(row)
	var back:=_sheet_button("CANCEL")
	back.pressed.connect(_close_choices)
	col.add_child(back)
	_scan(_sheet)

func _choose(index:int)->void:
	var choice:=_ref(_choice) as OptionButton
	var allowed:bool=_valid(choice) and _choice_modal==_navigation_modal() and index>=0 and index<choice.item_count and not choice.is_item_disabled(index) and not choice.is_item_separator(index)
	_close_choices()
	if not allowed:return
	var send:bool=choice.selected!=index or choice.allow_reselect
	choice.select(index)
	if send:choice.item_selected.emit(index)

func _close_choices()->void:
	if is_instance_valid(_sheet):
		_sheet.hide()
		_sheet.queue_free()
	_sheet=null
	_choice=null
	_choice_scene=null

func snapshot()->Dictionary:
	return {"direct_screen_events":true,"emulate_mouse_from_touch":Input.emulate_mouse_from_touch,"active_finger":_finger,"registered":_registered,"completed":_completed,"cancelled":_cancelled,"choice_sheet_open":is_instance_valid(_sheet)}

func _update_action_toggle()->void:
	if not is_instance_valid(_action_toggle):return
	var nav:Variant=get_parent()
	var source:Button=nav.main_menu_button
	_action_toggle.visible=is_instance_valid(source) and source.visible and not is_instance_valid(_sheet) and not is_instance_valid(_actions)
	if not _action_toggle.visible:return
	var r:=source.get_global_rect()
	var viewport_size:=get_viewport().get_visible_rect().size
	var x:=r.end.x+6.0
	if x+156.0>viewport_size.x-8.0:x=r.position.x-162.0
	_action_toggle.position=Vector2(maxf(8.0,x),r.position.y)
	_action_toggle.size=Vector2(156.0,MIN_TARGET)

func _open_actions()->void:
	_close_actions()
	_actions=ColorRect.new()
	_actions.name="TouchActionsSheet"
	_actions.color=Color(0.022,0.045,0.055,0.98)
	_actions.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(_actions)
	_actions.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin:=MarginContainer.new()
	for edge in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+edge,24)
	_actions.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroller:=ScrollContainer.new()
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroller)
	var col:=VBoxContainer.new()
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroller.add_child(col)
	var title:=Label.new()
	title.text="RUN CONTROLS"
	title.add_theme_font_size_override("font_size",26)
	col.add_child(title)
	var items:Dictionary={"pause":"PAUSE / RESUME","settings":"SETTINGS","modes":"MAIN MENU","restart_mode":"RESTART MODE"}
	var scene:=get_tree().current_scene
	if is_instance_valid(scene) and scene.has_method("touch_review_actions") and scene.has_method("touch_review_action"):
		items.merge(scene.touch_review_actions())
	for id in items:
		var button:=_sheet_button(items[id])
		button.pressed.connect(_action.bind(String(id)))
		col.add_child(button)
	var close:=_sheet_button("BACK TO GAME")
	close.pressed.connect(_close_actions)
	col.add_child(close)
	_scan(_actions)

func _action(id:String)->void:
	_close_actions()
	var nav:Variant=get_parent()
	match id:
		"pause":nav.open_pause()
		"settings":
			var settings:Variant=get_node_or_null("/root/PlayerSettings")
			if is_instance_valid(settings):settings.toggle_menu()
		"modes":nav.open_modes()
		"restart_mode":nav.restart()
		_:
			var scene:=get_tree().current_scene
			if is_instance_valid(scene) and scene.has_method("touch_review_actions") and scene.has_method("touch_review_action") and scene.touch_review_actions().has(id):scene.touch_review_action(id)

func _close_actions()->void:
	if is_instance_valid(_actions):
		_actions.hide()
		_actions.queue_free()
	_actions=null

func world_blocked()->bool:
	return _finger>=0 or _navigation_modal() or is_instance_valid(_sheet) or is_instance_valid(_actions)
