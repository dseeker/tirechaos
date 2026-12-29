extends RefCounted
## Controller navigation only for explicitly owned top modal surfaces. No
## InputMap mutation, synthetic keyboard events or ordinary game HUD actions.
const POSITIVE:="--controller-menu-review"
const NEGATIVE:="--no-controller-menu-review"
var consumed:Dictionary={}
# A focus/device boundary can lose the old release. Keep a tombstone only
# until that release or a fresh press on the same device/button arrives.
var abandoned:Dictionary={}
var armed:Dictionary={}
var armed_key:=""
var option_scope_id:=0
var options:Array[WeakRef]=[]
static func requested(args:PackedStringArray,web_positive:=false,web_negative:=false)->bool:
	return not NEGATIVE in args and not web_negative and (POSITIVE in args or web_positive)
static func enabled()->bool:
	var p:=false;var n:=false
	if OS.has_feature("web"):
		p=JavaScriptBridge.eval("new URLSearchParams(location.search).get('controller-menu-review') === '1'")==true
		n=JavaScriptBridge.eval("new URLSearchParams(location.search).get('no-controller-menu-review') === '1'")==true
	return requested(OS.get_cmdline_user_args(),p,n)
func cancel()->void:
	armed.clear();armed_key=""
func focus_changed(_focus:Control)->void:cancel()
func input_boundary(device:int=-1)->void:
	var prefix:="%d:"%device
	for key in consumed.keys():
		if device==-1 or str(key).begins_with(prefix):
			abandoned[key]=true;consumed.erase(key)
	if device==-1 or armed_key.begins_with(prefix):cancel()
func joy_connection_changed(device:int,_connected:bool)->void:input_boundary(device)
func object_id(value:Variant)->int:
	return value.get_instance_id() if is_instance_valid(value) else 0
func visible(control:Variant)->bool:
	return is_instance_valid(control) and control is Control and control.is_visible_in_tree()
func context(nav:Node)->Dictionary:
	var scene:Node=nav.get_tree().current_scene
	if not is_instance_valid(scene) or nav.pending_scene_change:return {}
	var owner:Node=nav.get_node_or_null("/root/PlayerSettings")
	var modal:Control;var scope:Control;var kind:=""
	if is_instance_valid(owner) and visible(owner.panel):
		modal=owner.panel;scope=owner.experimental_column if owner.experimental_visible else owner.settings_column;kind="settings-experimental" if owner.experimental_visible else "settings"
	elif nav.menu_open:
		if visible(nav.hub):modal=nav.hub;scope=modal;kind="navigation"
		elif visible(nav.pause_panel):modal=nav.pause_panel;scope=modal;kind="navigation"
	else:
		for key in ["exploration_panel","career_panel","mode_hub","garage_panel"]:
			if key in scene and visible(scene.get(key)):
				modal=scene.get(key);scope=modal;kind=key
				if key=="exploration_panel" and visible(modal.choice_overlay):scope=modal.choice_overlay
				break
	if not visible(modal) or not visible(scope):return {}
	if option_scope_id!=scope.get_instance_id():
		option_scope_id=scope.get_instance_id();options.clear()
		for candidate in scope.find_children("*","OptionButton",true,false):options.append(weakref(candidate))
	var focus:Control=nav.get_viewport().gui_get_focus_owner()
	var popup:PopupMenu;var option:OptionButton
	for candidate in options:
		var button:=candidate.get_ref() as OptionButton
		if not is_instance_valid(button):continue
		if button.is_visible_in_tree() and button.get_popup().visible:popup=button.get_popup();option=button;break
	return {"scene":scene,"modal":modal,"scope":scope,"kind":kind,"focus":focus,"popup":popup,"option":option}
func signature(c:Dictionary)->Dictionary:
	if c.is_empty():return {}
	var popup:PopupMenu=c.popup
	return {"scene":object_id(c.scene),"modal":object_id(c.modal),"scope":object_id(c.scope),"focus":object_id(c.focus),"popup":object_id(popup),"item":popup.get_focused_item() if is_instance_valid(popup) else -1}
func watch(c:Dictionary,nav:Node)->void:
	if c.is_empty():return
	for item in [c.modal,c.scope]:
		if not item.visibility_changed.is_connected(cancel):item.visibility_changed.connect(cancel)
	for candidate in options:
		var button:=candidate.get_ref() as OptionButton
		if not is_instance_valid(button):continue
		var popup:PopupMenu=button.get_popup()
		var callback:=popup_input.bind(nav,popup)
		if not popup.window_input.is_connected(callback):popup.window_input.connect(callback)
		if not popup.visibility_changed.is_connected(cancel):popup.visibility_changed.connect(cancel)
func refresh(nav:Node)->void:
	var c:=context(nav)
	if not armed.is_empty() and armed!=signature(c):cancel()
	watch(c,nav)
func popup_input(event:InputEvent,nav:Node,popup:PopupMenu)->void:
	if not is_instance_valid(nav):return
	if handle(nav,event):popup.set_input_as_handled()
func accept_allowed(c:Dictionary)->bool:
	if is_instance_valid(c.popup):
		var i:int=c.popup.get_focused_item()
		return i>=0 and i<c.popup.item_count and not c.popup.is_item_disabled(i) and not c.popup.is_item_separator(i)
	var target:Control=c.focus
	return visible(target) and target is BaseButton and not target.disabled and (target==c.scope or c.scope.is_ancestor_of(target))
func back_allowed(c:Dictionary)->bool:
	return not (c.focus is LineEdit or c.focus is TextEdit)
func accept(c:Dictionary)->void:
	if is_instance_valid(c.popup):
		var popup:PopupMenu=c.popup;var option:OptionButton=c.option;var index:=popup.get_focused_item()
		# Existing OptionButton item-selected callback; no synthetic input.
		var previous:=option.selected
		option.select(index);popup.hide();option.grab_focus()
		if previous!=index:option.item_selected.emit(index)
	else:
		var button:=c.focus as BaseButton
		button.press()
func back(c:Dictionary,nav:Node)->void:
	if is_instance_valid(c.popup):
		c.popup.hide();c.option.grab_focus();return
	match c.kind:
		"settings","settings-experimental":
			var settings:=nav.get_node_or_null("/root/PlayerSettings")
			if settings._close_dropdowns():return
			if settings.experimental_visible:settings._show_experimental(false)
			else:settings.toggle_menu()
		"navigation":nav.resume()
		"exploration_panel":c.modal.close()
		"career_panel","mode_hub","garage_panel":c.modal.hide()
func popup_step(popup:PopupMenu,direction:int)->void:
	var count:=popup.item_count
	if count<=0:return
	var index:=popup.get_focused_item()
	if index<0:index=-1 if direction>0 else 0
	for _attempt in count:
		index=posmod(index+direction,count)
		if not popup.is_item_disabled(index) and not popup.is_item_separator(index):
			popup.set_focused_item(index);popup.scroll_to_item(index);return
func handle(nav:Node,event:InputEvent)->bool:
	if not event is InputEventJoypadButton:return false
	var key:="%d:%d"%[event.device,event.button_index]
	# A new press after a lost release begins a new input epoch. It may
	# be ordinary gameplay (no modal), in which case do not consume it.
	if event.pressed:abandoned.erase(key)
	elif abandoned.has(key):
		abandoned.erase(key);return true
	var c:=context(nav)
	# Embedded/native PopupMenu is its own Viewport. Handle only its visible
	# D-pad rows so actual highlight movement cannot fall into parent gameplay.
	if event.button_index in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]:
		if not event.pressed:
			if consumed.has(key):consumed.erase(key);return true
			return false
		if c.is_empty() or not is_instance_valid(c.popup):return false
		if not consumed.has(key):
			consumed[key]=true;cancel();popup_step(c.popup,-1 if event.button_index==JOY_BUTTON_DPAD_UP else 1)
		return true
	if event.button_index not in [JOY_BUTTON_A,JOY_BUTTON_B]:return false
	if not event.pressed:
		if not consumed.has(key):return false
		consumed.erase(key)
		var commit:=armed_key==key and not armed.is_empty() and armed==signature(c)
		if armed_key==key:cancel()
		if commit and not c.is_empty():
			if event.button_index==JOY_BUTTON_A and accept_allowed(c):accept(c)
			elif event.button_index==JOY_BUTTON_B and back_allowed(c):back(c,nav)
		# A release owned at press stays consumed even after modal/focus loss.
		return true
	if consumed.has(key):return true
	if c.is_empty():return false
	consumed[key]=true
	cancel();watch(c,nav)
	if (event.button_index==JOY_BUTTON_A and accept_allowed(c)) or (event.button_index==JOY_BUTTON_B and back_allowed(c)):
		armed=signature(c);armed_key=key
	return true
