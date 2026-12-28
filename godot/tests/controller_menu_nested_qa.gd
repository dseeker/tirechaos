extends SceneTree
## Actual real controls and device input, no global InputMap edits.
var checks:=0
var failures:=0
var audit:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func frames(n:=3)->void:
	for i in n:await process_frame
func joy_edge(code:JoyButton,pressed:bool,device:=0,_window:Window=null)->void:
	var e:=InputEventJoypadButton.new();e.device=device;e.button_index=code;e.pressed=pressed;e.pressure=1. if pressed else 0.
	root.push_input(e,true)
	await process_frame
func joy(code:JoyButton,window:Window=null)->void:
	await joy_edge(code,true,0,window);await joy_edge(code,false,0,window)
func key(code:Key)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;root.push_input(e,true);await process_frame
func mouse(c:Control)->void:
	var p:=c.get_global_rect().get_center()
	var m:=InputEventMouseMotion.new();m.position=p;m.global_position=p;root.push_input(m,true);await process_frame
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;e.pressed=pressed;root.push_input(e,true);await process_frame
class Fixture extends Node3D:
	var career_panel:Control
	var garage_panel:Control
	var state:="READY"
	var shots:=5
	var biome:=0
	const MAX_SHOTS:=5
	var career:=preload("res://scripts/career_runtime.gd").new()
	var tire_index:=0
	var unlocked:=[0]
	var practice_mode:=false
	func _ready()->void:career.setup(true)
	func _select_tire(i:int)->void:tire_index=i;career.select(i)
	func _tire_available(i:int)->bool:return i==0
	func _career_set_stage(s:int,m:int)->bool:biome=s;return career.set_mode(m)
	func _apply_career_livery()->void:pass
	func _apply_career_fitting()->void:pass
	func _unhandled_input(e:InputEvent)->void:
		if is_instance_valid(career_panel) and career_panel.visible and e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:career_panel.hide()
		if is_instance_valid(garage_panel) and garage_panel.visible and e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:garage_panel.hide()
func run()->void:
	audit="--audit-original" in OS.get_cmdline_user_args()
	var f:=Fixture.new();f.scene_file_path="res://scenes/descent_next_gen.tscn";root.add_child(f);current_scene=f;await frames()
	var nav:=root.get_node("ModeNavigation");var settings:=root.get_node("PlayerSettings")
	# Actual controller cannot trigger gameplay UI outside an owned modal.
	var outside:=Button.new();outside.text="GAMEPLAY LAUNCH GUARD";f.add_child(outside);outside.grab_focus();var presses:=[0];outside.pressed.connect(func():presses[0]+=1)
	await joy(JOY_BUTTON_A);await joy(JOY_BUTTON_B);check(presses[0]==0 and not paused,"ordinary focused nonmodal gameplay button not activated or paused")
	await key(KEY_ESCAPE);check(nav.pause_panel.visible and paused,"actual keyboard pause")
	await joy_edge(JOY_BUTTON_A,true);check(paused and nav.pause_panel.visible,"A held does not resume before actual release")
	await joy(JOY_BUTTON_DPAD_DOWN);await joy_edge(JOY_BUTTON_A,false);check(paused and nav.pause_panel.visible and root.gui_get_focus_owner()==nav.restart_button,"held A focus-crossing release cannot restart or resume")
	await joy(JOY_BUTTON_DPAD_UP);await joy_edge(JOY_BUTTON_A,true);await key(KEY_F12);check(settings.panel.visible and paused,"keyboard Settings opens during held controller A")
	settings.return_button.grab_focus();await joy_edge(JOY_BUTTON_A,false);check(settings.panel.visible and nav.pause_panel.visible,"held A cannot cross modal and activate Settings Return")
	# Dropdown focus, actual native popup path. Source QA uses real embedded Window input;
	# physical controller hardware and external native window gate remain separate.
	var option:OptionButton=settings.controls["quality"]
	option.grab_focus();var before:=option.selected;await joy(JOY_BUTTON_A);await frames()
	check(option.get_popup().visible!=audit,"controller A opens actual quality OptionButton")
	if audit:option.show_popup();await frames()
	var popup:=option.get_popup();check(popup.visible,"actual settings dropdown visible")
	var popup_events:=[0]
	popup.window_input.connect(func(event:InputEvent):
		if event is InputEventJoypadButton:popup_events[0]+=1)
	# Actual popup-local D-pad and A release target. Never emit item_selected from fixture.
	var initial_highlight:=popup.get_focused_item()
	var step:JoyButton=JOY_BUTTON_DPAD_UP if initial_highlight>=option.item_count-1 else JOY_BUTTON_DPAD_DOWN
	await joy(step,popup);await frames()
	if not audit and popup.get_focused_item()==before:await joy(step,popup);await frames()
	var target:=popup.get_focused_item();print("POPUP_CONTROLLER_FOCUS ",initial_highlight," -> ",target," / ",option.item_count);check(((target!=initial_highlight)!=audit) and (audit or target>=0) and option.selected==before,"expected actual popup D-pad highlight outcome without selection")
	await joy(JOY_BUTTON_A,popup);await frames()
	check((not popup.visible and option.selected==target)!=audit,"actual popup-local A selects highlighted row and closes dropdown")
	if audit:popup.hide()
	option.grab_focus();await joy(JOY_BUTTON_A);await frames()
	if audit:option.show_popup();await frames()
	var chosen:=option.selected;await joy(JOY_BUTTON_B,popup);await frames()
	check((not popup.visible and settings.panel.visible and option.selected==chosen)!=audit,"actual popup B dismisses only dropdown without selection")
	check(popup_events[0]>=6,"root input actually routed into embedded PopupMenu Window signal")
	if popup.visible:popup.hide()
	# Actual settings check toggle semantics preserved through BaseButton.press.
	var toggle:CheckButton=settings.controls["reduce_motion"]
	var was:=toggle.button_pressed;toggle.grab_focus();await joy(JOY_BUTTON_A);await frames();check((toggle.button_pressed!=was)!=audit,"actual controller A toggles saved comfort setting")
	if not audit:await joy(JOY_BUTTON_A);check(toggle.button_pressed==was,"second actual A restores original comfort setting")
	settings.experimental_button.grab_focus();await joy(JOY_BUTTON_A);await frames();check(settings.experimental_visible!=audit,"actual A opens experimental settings nested pane")
	if audit:await key(KEY_ENTER)
	await joy(JOY_BUTTON_B);await frames();check((not settings.experimental_visible and settings.panel.visible)!=audit,"actual B unwinds only experimental pane")
	if settings.experimental_visible:await key(KEY_ESCAPE)
	await joy(JOY_BUTTON_B);await frames();check((not settings.panel.visible and nav.pause_panel.visible)!=audit,"actual B unwinds Settings then remains in Pause")
	if settings.panel.visible:await key(KEY_ESCAPE)
	await joy_edge(JOY_BUTTON_B,true);await key(KEY_ESCAPE);await frames();check(not paused and not nav.pause_panel.visible,"keyboard Escape safely closes pause during held B")
	await key(KEY_ESCAPE);await joy_edge(JOY_BUTTON_B,false);check(paused and nav.pause_panel.visible,"stale B release after close/reopen cannot resume new pause")
	await joy_edge(JOY_BUTTON_A,true,0);await joy_edge(JOY_BUTTON_A,false,1);check(paused,"other controller device release cannot activate held A")
	await joy_edge(JOY_BUTTON_A,false,0);check((not paused)!=audit,"matching original controller release only activates original owned action")
	if paused:await key(KEY_ESCAPE)
	# Existing actual keyboard and pointer callbacks unaffected.
	await key(KEY_ESCAPE);await key(KEY_ENTER);check(not paused,"actual keyboard Enter resumes pause unchanged")
	await key(KEY_ESCAPE);await mouse(nav.resume_button);check(not paused,"actual mouse Resume unchanged")
	# Real Garage controls with real runtime authority, lightweight scene owner.
	f.career_panel=load("res://scripts/career_garage.gd").new();f.career_panel.game=f;f.add_child(f.career_panel);f.career_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);f.career_panel.toggle();await frames(6)
	var g:=f.career_panel;var original:=f.career.selected_id;g.rows[1].grab_focus();await joy(JOY_BUTTON_A);await frames()
	check((g.inspected==1)!=audit and f.career.selected_id==original,"actual locked Garage card inspect via A cannot equip")
	var mode_picker:OptionButton=g.mode_picker;var previous_mode:int=f.career.mode;var pending_before:=mode_picker.selected
	mode_picker.grab_focus();await joy(JOY_BUTTON_A);await frames()
	check(mode_picker.get_popup().visible!=audit,"actual A opens Garage pending mode dropdown")
	if audit:mode_picker.show_popup();await frames()
	var menu_popup:=mode_picker.get_popup();var mode_highlight:=menu_popup.get_focused_item()
	var mode_step:JoyButton=JOY_BUTTON_DPAD_UP if mode_highlight>=mode_picker.item_count-1 else JOY_BUTTON_DPAD_DOWN
	await joy(mode_step,menu_popup);await frames()
	if not audit and menu_popup.get_focused_item()==pending_before:await joy(mode_step,menu_popup);await frames()
	var next_mode:=menu_popup.get_focused_item();check((next_mode!=mode_highlight)!=audit and mode_picker.selected==pending_before,"actual D-pad changes only Garage pending mode highlight")
	await joy(JOY_BUTTON_A,menu_popup);await frames()
	check((not menu_popup.visible and mode_picker.selected!=pending_before)!=audit and f.career.mode==previous_mode and f.career.selected_id==original,"Garage dropdown A only changes pending route, no physical equip or active mode change")
	if menu_popup.visible:menu_popup.hide()
	await joy(JOY_BUTTON_B);await frames();check((not g.visible)!=audit and f.career.selected_id==original,"actual B closes Garage without record/equip change")
	if g.visible:await key(KEY_ESCAPE)
	f.garage_panel=load("res://scripts/tire_garage.gd").new();f.garage_panel.game=f;f.add_child(f.garage_panel);f.garage_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);f.garage_panel.toggle();await frames(5)
	var legacy:=f.garage_panel;legacy.cards[0].grab_focus();await joy(JOY_BUTTON_A);await frames();check((not legacy.visible)!=audit and f.tire_index==0,"actual legacy Garage A selects same unlocked tire")
	if legacy.visible:await key(KEY_ESCAPE)
	legacy.toggle();await frames();await joy(JOY_BUTTON_B);await frames();check((not legacy.visible)!=audit,"actual B closes legacy Garage")
	if legacy.visible:await key(KEY_ESCAPE)
	check(presses[0]==0,"no controller leakage to nonmodal gameplay launch guard")
	print("CONTROLLER NESTED QA %d assertions, %d failures"%[checks,failures]);quit(1 if failures>0 else 0)
