class_name TouchFirstControls
extends CanvasLayer
## Session-latched direct screen-touch route. Never converts touch into a
## mouse/key event. Real controls remain the authoritative UI/score callbacks.
const MIN_TARGET:=44.0
const DRAG_THRESHOLD:=12.0
var _target:WeakRef
var _scroll:WeakRef
var _scroll_origin:=Vector2.ZERO
var _scroll_active:=false
# Horizontal slider inside an actual vertically scrollable surface: no
# value change until real tap release or dominant horizontal intent.
var _slider_pending:=false
var _slider_intent:=0 # 0 undecided, 1 horizontal adjustment, 2 vertical scroll
var _scroll_drag_events:=0
var _scroll_distance:=0.0
var _charge:WeakRef
var _finger:=-1
var _secondary_finger:=-1
var _map_pair_cancellations:=0
var _map_secondary_claims:=0
var _origin:=Vector2.ZERO
var _last:=Vector2.ZERO
var _dragged:=false
var _modal_id:=""
var _custom_owner:=false
var _blocked_fingers:Dictionary={}
var _native_reflow_blocked:Dictionary={}
var _world_owner:WeakRef
var _world_finger:=-1
var _world_modal_id:=""
var _target_metrics:Dictionary={}
var _minimum_controls:Dictionary={}
var _old_emulate_mouse:=false
var _old_emulate_touch:=false
var _sheet:ColorRect
var _choice:WeakRef
var _choice_modal_id:=""
var _actions_modal_id:=""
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
	get_viewport().size_changed.connect(_resize_boundary)
	_target_metrics=TouchFirstProfile.target_metrics(self)
	_scan(get_tree().root)
	_action_toggle=_sheet_button("TOUCH ACTIONS")
	_action_toggle.name="TouchActionToggle"
	_action_toggle.custom_minimum_size=Vector2(156,MIN_TARGET)
	_action_toggle.pressed.connect(_open_actions)
	add_child(_action_toggle)

func _exit_tree()->void:
	_cancel()
	_cancel_world()
	Input.emulate_mouse_from_touch=_old_emulate_mouse
	Input.emulate_touch_from_mouse=_old_emulate_touch

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT or what==NOTIFICATION_APPLICATION_PAUSED:
		_boundary()

func _on_node_added(node:Node)->void:
	# Nodes may be created and freed in the same scene-build frame. Queue
	# only the immutable ID, never a typed reference to a destroyed node.
	if node is Control:_register_instance.call_deferred(node.get_instance_id())

func _register_instance(id:int)->void:
	if not is_instance_id_valid(id):return
	var node:Variant=instance_from_id(id)
	if is_instance_valid(node) and node is Control and node.is_inside_tree():_register(node)

func _scan(node:Node)->void:
	_register(node)
	for child in node.get_children():_scan(child)

func _register(node:Node)->void:
	if not is_instance_valid(node) or not node.is_inside_tree():return
	if not node is Control:return
	var control:=node as Control
	var interactive:=control is BaseButton or control is Slider or control is LineEdit
	# Raw ScreenTouch/Drag stops at STOP-filter controls even where mouse
	# scroll-wheel propagation would continue. Bind real passive container
	# surfaces inside a real scroll, but never steal custom map/dial input.
	var passive_scroll:=control is ScrollContainer or ((control is Container or control is Label or control is ColorRect) and is_instance_valid(_find_scroll(control)) and control.mouse_filter!=Control.MOUSE_FILTER_IGNORE and not control is SpinBox and not control.has_method("touch_review_active"))
	if not interactive and not passive_scroll:return
	if control.gui_input.is_connected(_gui.bind(control)):return
	control.gui_input.connect(_gui.bind(control))
	if interactive:
		_minimum_controls[control.get_instance_id()]={"ref":weakref(control),"original":control.custom_minimum_size}
		_apply_minimum(control,control.custom_minimum_size)
	_registered+=1

func _navigation_modal()->bool:
	var nav:Variant=get_parent()
	return bool(nav.menu_open) or bool(nav._other_modal_visible())

func _modal_identity()->String:
	var nav:Variant=get_parent()
	var parts:=PackedStringArray([str(nav.menu_open),str(nav.pending_scene_change),str(get_tree().paused)])
	for panel in [nav.pause_panel,nav.hub]:
		if is_instance_valid(panel) and panel.visible:parts.append(str(panel.get_instance_id()))
	var settings:Variant=get_node_or_null("/root/PlayerSettings")
	if is_instance_valid(settings) and is_instance_valid(settings.panel) and settings.panel.visible:
		parts.append(str(settings.panel.get_instance_id()))
		parts.append(str(settings.experimental_visible))
	var scene:=get_tree().current_scene
	if is_instance_valid(scene):
		parts.append(str(scene.get_instance_id()))
		for key in ["mode_hub","career_panel","garage_panel","exploration_panel"]:
			if key in scene:
				var panel:Variant=scene.get(key)
				if is_instance_valid(panel) and panel is Control and panel.visible:
					parts.append(str(panel.get_instance_id()))
					if "choice_overlay" in panel:
						var overlay:Variant=panel.get("choice_overlay")
						if is_instance_valid(overlay) and overlay.visible:parts.append(str(overlay.get_instance_id()))
	return "|".join(parts)

func target_minimum()->float:
	return float(_target_metrics.get("minimum_logical",MIN_TARGET))

func _apply_minimum(control:Control,original:Vector2)->void:
	var extent:=target_minimum()
	control.custom_minimum_size=Vector2(maxf(original.x,extent),maxf(original.y,extent))

func _resize_boundary()->void:
	var nav:Variant=get_parent()
	if not OS.has_feature("ios") or not is_instance_valid(nav) or not nav.native_safe_reflow_active() or not _cancel_native_reflow_owners():_boundary()
	_target_metrics=TouchFirstProfile.target_metrics(self)
	for id in _minimum_controls.keys():
		var entry:Dictionary=_minimum_controls[id]
		var control:Control=entry.ref.get_ref()
		if is_instance_valid(control):_apply_minimum(control,entry.original)
		else:_minimum_controls.erase(id)

func cancel_native_hub_reflow(hub:Control)->bool:
	# One exact actual native open Hub owns the layout operation. Never cancel
	# ordinary, Web, headless, embedded Hub or an unrelated modal.
	var args:=OS.get_cmdline_user_args()
	if not OS.has_feature("ios") or DisplayServer.get_name()=="headless" or "--native-touch-safe-area-review" not in args or "--no-native-touch-safe-area-review" in args:return false
	var nav:Variant=get_parent()
	if not ExperimentalFeatures.runtime_requested(&"touch_first_controls") or not is_instance_valid(hub) or not hub.is_visible_in_tree() or nav.hub!=hub or not nav.menu_open:return false
	# Refuse an underlying Hub callback if Settings now overlays it. The
	# native owner must be retired before the exact Settings panel is shown.
	var settings:Variant=get_node_or_null("/root/PlayerSettings")
	if is_instance_valid(settings) and is_instance_valid(settings.panel) and settings.panel.visible:return false
	return _cancel_native_reflow_owners()

func cancel_native_surface_reflow(kind:String,content:Control,backdrop:Control,scene:Node)->bool:
	# Same authoritative native touch cancellation; only an explicitly
	# registered actual topmost surface may request a reflow.
	var args:=OS.get_cmdline_user_args()
	if not OS.has_feature("ios") or DisplayServer.get_name()=="headless" or "--native-touch-safe-area-review" not in args or "--no-native-touch-safe-area-review" in args:return false
	var nav:Variant=get_parent()
	if not ExperimentalFeatures.runtime_requested(&"touch_first_controls") or not is_instance_valid(nav) or not nav.native_safe_surface_current(kind,content,backdrop,scene):return false
	return _cancel_native_reflow_owners()

func _cancel_native_reflow_owners()->bool:
	# Native review reflow cancels only the actual held GUI/map/world owner
	# via its existing callback. Keep those exact indices blocked until
	# their real release; a genuine fresh press may reuse an old index.
	var held:=_native_reflow_blocked.duplicate()
	for index in _blocked_fingers:held[index]=true
	for index in [_finger,_secondary_finger,_world_finger]:
		if index>=0:held[index]=true
	if held.size()>32:return false
	_cancel()
	_cancel_world()
	_native_reflow_blocked=held
	for index in held:_blocked_fingers[index]=true
	for id in _minimum_controls.keys():
		var entry:Dictionary=_minimum_controls[id]
		if not is_instance_valid(entry.ref.get_ref()):_minimum_controls.erase(id)
	_close_choices()
	_close_actions()
	return true

func _boundary()->void:
	_cancel()
	_cancel_world()
	_blocked_fingers.clear()
	_native_reflow_blocked.clear()
	for id in _minimum_controls.keys():
		var entry:Dictionary=_minimum_controls[id]
		if not is_instance_valid(entry.ref.get_ref()):_minimum_controls.erase(id)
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
	if _finger>=0 or _world_finger>=0 or _blocked_fingers.has(event.index):
		control.accept_event();return
	if not _valid(control):return
	if is_instance_valid(_sheet) and not _sheet.is_ancestor_of(control):return
	if is_instance_valid(_actions) and not _actions.is_ancestor_of(control):return
	_target=weakref(control)
	_finger=event.index
	_origin=control.get_global_transform_with_canvas()*event.position
	_last=_origin
	_dragged=false
	_modal_id=_modal_identity()
	var scroll:=_find_scroll(control)
	_scroll=weakref(scroll) if is_instance_valid(scroll) else null
	_scroll_origin=Vector2(scroll.scroll_horizontal,scroll.scroll_vertical) if is_instance_valid(scroll) else Vector2.ZERO
	_scroll_active=false
	_slider_pending=control is HSlider and is_instance_valid(scroll) and scroll.vertical_scroll_mode!=ScrollContainer.SCROLL_MODE_DISABLED and scroll.get_v_scroll_bar().max_value>scroll.get_v_scroll_bar().page+.1
	_slider_intent=0
	var charge:=_find_charge(control)
	_charge=weakref(charge) if is_instance_valid(charge) else null
	if is_instance_valid(charge):
		control.grab_focus()
		charge._begin_charge()
	elif control is Slider and not _slider_pending:
		_slider(control,event.position)
	control.accept_event()

func _input(event:InputEvent)->void:
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):return
	if _native_reflow_blocked.has(event.index):
		if event is InputEventScreenTouch and event.pressed:
			_native_reflow_blocked.erase(event.index);_blocked_fingers.erase(event.index)
		else:
			if event is InputEventScreenTouch and not event.pressed:
				_native_reflow_blocked.erase(event.index);_blocked_fingers.erase(event.index)
			get_viewport().set_input_as_handled();return
	# iOS reports real canceled touches with position (-1,-1). Terminate
	# only this custom owner before any coordinate conversion or selection.
	if event is InputEventScreenTouch and not event.pressed and event.canceled and _custom_owner and event.index in [_finger,_secondary_finger]:
		if _secondary_finger>=0:_cancel_map_pair(event.index)
		else:_cancel()
		get_viewport().set_input_as_handled();return
	if _blocked_fingers.has(event.index):
		if event is InputEventScreenTouch and not event.pressed:_blocked_fingers.erase(event.index)
		get_viewport().set_input_as_handled();return
	if _world_finger>=0:
		if _world_modal_id!=_modal_identity() or not is_instance_valid(_ref(_world_owner)):_cancel_world()
		elif event.index!=_world_finger:
			if event is InputEventScreenTouch and event.pressed:_blocked_fingers[event.index]=true
			get_viewport().set_input_as_handled();return
		else:
			if event is InputEventScreenTouch and not event.pressed:_finish_world.call_deferred(event.index)
			return
	if _finger<0:return
	var control:=_control()
	if not _valid(control) or _modal_id!=_modal_identity():
		_cancel()
		get_viewport().set_input_as_handled();return
	var local:Vector2=control.get_global_transform_with_canvas().affine_inverse()*event.position
	if event.index!=_finger:
		# Only the explicitly map-owned second finger may enter the same
		# gesture; all other indexed owners remain blocked as before.
		if _custom_owner and event.index==_secondary_finger:
			if event is InputEventScreenTouch and not event.pressed and event.canceled:
				_cancel_map_pair(event.index)
			elif control.has_method("touch_review_secondary_continue"):
				control.touch_review_secondary_continue(event,local)
				if event is InputEventScreenTouch and not event.pressed:_secondary_finger=-1
			get_viewport().set_input_as_handled();return
		if _custom_owner and _secondary_finger<0 and event is InputEventScreenTouch and event.pressed and not event.canceled and control.has_method("touch_review_secondary_begin"):
			if _visible_touch_point(control,event.position) and control.touch_review_secondary_begin(event.index,local):
				_secondary_finger=event.index
				_map_secondary_claims+=1
				get_viewport().set_input_as_handled();return
			elif control.has_method("touch_review_secondary_rejected"):control.touch_review_secondary_rejected()
		if event is InputEventScreenTouch and event.pressed:_blocked_fingers[event.index]=true
		get_viewport().set_input_as_handled();return
	if _custom_owner:
		if not control.has_method("touch_review_active") or not control.touch_review_active():
			_cancel()
		elif event is InputEventScreenTouch and not event.pressed and event.canceled and _secondary_finger>=0:
			_cancel_map_pair(event.index)
		else:
			control.touch_review_continue(event,local)
			if event is InputEventScreenTouch and not event.pressed:
				if _secondary_finger>=0:_blocked_fingers[_secondary_finger]=true
				_clear_capture()
		get_viewport().set_input_as_handled();return
	if event is InputEventScreenDrag:
		_last=event.position
		_dragged=_dragged or event.position.distance_to(_origin)>DRAG_THRESHOLD
		if _slider_pending and _slider_intent==0:
			var delta:Vector2=event.position-_origin
			# Axis lock is decided once, beyond the existing drag threshold.
			# A dominant vertical swipe never modifies the slider, even
			# transiently, so it cannot produce an unintended saved preference.
			if absf(delta.y)>DRAG_THRESHOLD and absf(delta.y)>absf(delta.x)*1.2:
				_slider_intent=2
			elif absf(delta.x)>DRAG_THRESHOLD and absf(delta.x)>absf(delta.y)*1.2:
				_slider_intent=1
		if _slider_pending and _slider_intent==2:
			_drag_actual_scroll(event.position)
		elif control is Slider:
			if not _slider_pending or _slider_intent==1:_slider(control,local)
		elif _dragged:
			var charge:=_ref(_charge) as GolfTimingHUD
			if is_instance_valid(charge):charge._cancel_charge()
			_drag_actual_scroll(event.position)
		get_viewport().set_input_as_handled()
		return
	if event.pressed:return
	var was_charge:=_ref(_charge) as GolfTimingHUD
	var commit:bool=not event.canceled and (not _dragged or control is Slider) and Rect2(Vector2.ZERO,control.size).has_point(local)
	if _slider_pending:
		commit=commit and (_slider_intent==1 or (_slider_intent==0 and not _dragged))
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

func _drag_actual_scroll(point:Vector2)->void:
	var scroll:=_ref(_scroll) as ScrollContainer
	if not is_instance_valid(scroll):return
	# Accepted actual raw press owns this scroll; the native handler does
	# not receive a duplicate touch. Preserve source cumulative travel.
	if not _scroll_active:
		_scroll_active=true
		var focus:=get_viewport().gui_get_focus_owner()
		if is_instance_valid(focus) and scroll.is_ancestor_of(focus):focus.release_focus()
		_target=weakref(scroll)
	var transform:=scroll.get_global_transform_with_canvas().affine_inverse()
	var displacement:Vector2=transform*point-transform*_origin
	var previous:=Vector2(scroll.scroll_horizontal,scroll.scroll_vertical)
	if scroll.vertical_scroll_mode!=ScrollContainer.SCROLL_MODE_DISABLED:scroll.scroll_vertical=roundi(_scroll_origin.y-displacement.y)
	if scroll.horizontal_scroll_mode!=ScrollContainer.SCROLL_MODE_DISABLED:scroll.scroll_horizontal=roundi(_scroll_origin.x-displacement.x)
	var travelled:=previous.distance_to(Vector2(scroll.scroll_horizontal,scroll.scroll_vertical))
	if travelled>0.0:
		_scroll_drag_events+=1
		_scroll_distance+=travelled

func _slider(control:Slider,point:Vector2)->void:
	var ratio:=point.x/maxf(1.0,control.size.x)
	if control is VSlider:ratio=1.0-point.y/maxf(1.0,control.size.y)
	control.ratio=clampf(ratio,0.0,1.0)

func _clear_capture()->void:
	_finger=-1
	_secondary_finger=-1
	_target=null
	_scroll=null
	_scroll_active=false
	_slider_pending=false
	_slider_intent=0
	_charge=null
	_dragged=false
	_custom_owner=false

func _cancel_map_pair(released:int)->void:
	# A native canceled or matched genuine DOM-canceled member terminates
	# that pair only. Suppress the still-held partner until its own release;
	# it cannot activate a control after the map commits its last view.
	if _finger>=0 and _finger!=released:_blocked_fingers[_finger]=true
	if _secondary_finger>=0 and _secondary_finger!=released:_blocked_fingers[_secondary_finger]=true
	_secondary_finger=-1
	_map_pair_cancellations+=1
	_cancel()

func _cancel()->void:
	if _finger<0:return
	if _secondary_finger>=0:
		_blocked_fingers[_secondary_finger]=true
		_blocked_fingers[_finger]=true
	var charge:=_ref(_charge) as GolfTimingHUD
	if is_instance_valid(charge):charge._cancel_charge()
	var control:=_control()
	if _custom_owner and is_instance_valid(control) and control.has_method("touch_review_cancel"):control.touch_review_cancel()
	_clear_capture()
	_cancelled+=1

func _process(_delta:float)->void:
	_update_action_toggle()
	if _finger>=0 and (not _valid(_control()) or _modal_id!=_modal_identity()):_cancel()
	if _world_finger>=0 and (_world_modal_id!=_modal_identity() or not is_instance_valid(_ref(_world_owner))):_cancel_world()
	if is_instance_valid(_sheet):
		var choice:=_ref(_choice) as OptionButton
		if not _valid(choice) or _choice_modal_id!=_modal_identity() or _ref(_choice_scene)!=get_tree().current_scene:_close_choices()
	if is_instance_valid(_actions) and _actions_modal_id!=_modal_identity():_close_actions()

func _sheet_button(label:String)->Button:
	var button:=Button.new()
	button.text=label
	button.custom_minimum_size=Vector2(0,MIN_TARGET+8.0)
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size",20)
	return button

func native_swiss_touch_sheet_visible()->bool:
	return (is_instance_valid(_sheet) and _sheet.is_visible_in_tree()) or (is_instance_valid(_actions) and _actions.is_visible_in_tree())

func _native_swiss_before_sheet(sheet:Control,kind:String)->void:
	if not OS.has_feature("ios"):return
	var nav:Variant=get_parent()
	if is_instance_valid(nav):nav.native_swiss_before_touch_sheet(self,sheet,kind)

func _native_swiss_after_sheet(sheet:Control,kind:String)->void:
	if not OS.has_feature("ios") or not is_instance_valid(sheet):return
	var nav:Variant=get_parent()
	if is_instance_valid(nav):nav.native_swiss_after_touch_sheet(self,sheet,kind)

func _open_choices(option:OptionButton)->void:
	_close_choices()
	var next_sheet:=ColorRect.new();next_sheet.name="TouchChoiceSheet"
	# Before assigning the actual sheet: an existing native Swiss owner's
	# cancellation must not close this new pending node or clear its choice.
	_native_swiss_before_sheet(next_sheet,"choice")
	_choice=weakref(option)
	_choice_modal_id=_modal_identity()
	_choice_scene=weakref(get_tree().current_scene) if is_instance_valid(get_tree().current_scene) else null
	_sheet=next_sheet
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
	var allowed:bool=_valid(choice) and _choice_modal_id==_modal_identity() and index>=0 and index<choice.item_count and not choice.is_item_disabled(index) and not choice.is_item_separator(index)
	_close_choices()
	if not allowed:return
	var send:bool=choice.selected!=index or choice.allow_reselect
	choice.select(index)
	if send:choice.item_selected.emit(index)

func _close_choices()->void:
	var closing:=_sheet
	if is_instance_valid(_sheet):
		_sheet.hide()
		_sheet.queue_free()
	_sheet=null
	_choice=null
	_choice_scene=null
	_native_swiss_after_sheet(closing,"choice")

func snapshot()->Dictionary:
	var row:Dictionary={"direct_screen_events":true,"emulate_mouse_from_touch":Input.emulate_mouse_from_touch,"active_finger":_finger,"secondary_finger":_secondary_finger,"map_secondary_claims":_map_secondary_claims,"map_pair_cancellations":_map_pair_cancellations,"registered":_registered,"completed":_completed,"cancelled":_cancelled,"choice_sheet_open":is_instance_valid(_sheet),"minimum_target":target_minimum(),"target_metrics":_target_metrics,"world_finger":_world_finger,"blocked_fingers":_blocked_fingers.size(),"scroll_drag_events":_scroll_drag_events,"scroll_distance_logical":_scroll_distance,"slider_pending":_slider_pending,"slider_intent":_slider_intent}
	return row

func _update_action_toggle()->void:
	if not is_instance_valid(_action_toggle):return
	var nav:Variant=get_parent()
	var source:Button=nav.main_menu_button
	_action_toggle.visible=is_instance_valid(source) and source.visible and not is_instance_valid(_sheet) and not is_instance_valid(_actions)
	if not _action_toggle.visible:return
	var r:=source.get_global_rect()
	var viewport_size:=get_viewport().get_visible_rect().size
	var width:=maxf(maxf(156.0,target_minimum()),_action_toggle.get_combined_minimum_size().x)
	var x:=r.end.x+6.0
	if x+width>viewport_size.x-8.0:x=r.position.x-width-6.0
	_action_toggle.position=Vector2(maxf(8.0,x),r.position.y)
	_action_toggle.size=Vector2(width,target_minimum())

func _open_actions()->void:
	_close_actions()
	var next_sheet:=ColorRect.new();next_sheet.name="TouchActionsSheet"
	_native_swiss_before_sheet(next_sheet,"actions")
	_actions_modal_id=_modal_identity()
	_actions=next_sheet
	_actions.color=Color(0.022,0.045,0.055,0.98)
	_actions.mouse_filter=Control.MOUSE_FILTER_STOP
	add_child(_actions)
	_actions.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin:=MarginContainer.new()
	for edge in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+edge,24)
	_actions.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shell:=VBoxContainer.new()
	margin.add_child(shell)
	var title:=Label.new()
	title.text="RUN CONTROLS"
	title.add_theme_font_size_override("font_size",26)
	shell.add_child(title)
	var scroller:=ScrollContainer.new()
	scroller.name="TouchActionsScroll"
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroller.size_flags_vertical=Control.SIZE_EXPAND_FILL
	shell.add_child(scroller)
	var col:=VBoxContainer.new()
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroller.add_child(col)
	var items:Dictionary={}
	var scene:=get_tree().current_scene
	if is_instance_valid(scene) and scene.has_method("touch_review_actions") and scene.has_method("touch_review_action"):
		items.merge(scene.touch_review_actions())
	items.merge({"pause":"PAUSE / RESUME","settings":"SETTINGS","modes":"MAIN MENU","restart_mode":"RESTART MODE"})
	for id in items:
		var button:=_sheet_button(items[id])
		button.pressed.connect(_action.bind(String(id)))
		col.add_child(button)
	var close:=_sheet_button("BACK TO GAME")
	close.pressed.connect(_close_actions)
	shell.add_child(close)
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
	var closing:=_actions
	if is_instance_valid(_actions):
		_actions.hide()
		_actions.queue_free()
	_actions=null
	_native_swiss_after_sheet(closing,"actions")

func world_blocked(owner:Node)->bool:
	return _finger>=0 or (_world_finger>=0 and _ref(_world_owner)!=owner) or _navigation_modal() or is_instance_valid(_sheet) or is_instance_valid(_actions)

func claim_custom(control:Control,index:int,local:Vector2)->bool:
	if _finger>=0 or _world_finger>=0 or _blocked_fingers.has(index) or not _valid(control):return false
	if is_instance_valid(_sheet) or is_instance_valid(_actions):return false
	_target=weakref(control)
	_finger=index
	_custom_owner=true
	_origin=control.get_global_transform_with_canvas()*local
	_last=_origin
	_modal_id=_modal_identity()
	return true

func claim_world(owner:Node,index:int)->bool:
	if _world_finger>=0 or world_blocked(owner) or _blocked_fingers.has(index):return false
	_world_owner=weakref(owner);_world_finger=index;_world_modal_id=_modal_identity()
	return true

func release_world(owner:Node,index:int)->void:
	if _world_finger==index and _ref(_world_owner)==owner:
		_world_finger=-1;_world_owner=null

func _finish_world(index:int)->void:
	if _world_finger==index:_cancel_world()

func _cancel_world()->void:
	if _world_finger<0:return
	var owner:Variant=_ref(_world_owner)
	_world_finger=-1;_world_owner=null
	if is_instance_valid(owner) and owner.has_method("touch_review_cancel_world"):owner.touch_review_cancel_world()


func _visible_touch_point(control:Control,point:Vector2)->bool:
	var area:=control.get_global_rect().intersection(get_viewport().get_visible_rect())
	var parent:=control.get_parent()
	while is_instance_valid(parent):
		if parent is Control and (parent.clip_contents or parent is ScrollContainer):area=area.intersection(parent.get_global_rect())
		parent=parent.get_parent()
	return area.has_point(point)
