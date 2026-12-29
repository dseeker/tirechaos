extends SceneTree
## Actual input dispatch to existing ModeNavigation/Settings GUI, with explicit
## simulated engine focus loss/joy_connection_changed boundaries. No hardware
## controller claim. Original audit preserves the expected lifecycle defects.
var checks:=0
var failures:=0
var audit:=false
var nav:Node
var settings:Node
var observed:Dictionary={}
class Fixture extends Node3D:
	var gameplay_edges:Array[Dictionary]=[]
	func _unhandled_input(event:InputEvent)->void:
		if event is InputEventJoypadButton:gameplay_edges.append({"device":event.device,"button":event.button_index,"pressed":event.pressed})
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func expect_recovered(ok:bool,msg:String)->void:
	observed[msg]=ok;check(ok!=audit,msg)
func frames(n:=3)->void:
	for i in n:await process_frame
func joy_edge(code:JoyButton,pressed:bool,device:=0)->void:
	var e:=InputEventJoypadButton.new();e.device=device;e.button_index=code;e.pressed=pressed;e.pressure=1. if pressed else 0.
	root.push_input(e,true);await process_frame
func joy(code:JoyButton,device:=0)->void:
	await joy_edge(code,true,device);await joy_edge(code,false,device)
func key(code:Key)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;root.push_input(e,true);await process_frame
func pause_for_test()->void:
	if not paused:await key(KEY_ESCAPE)
	nav.resume_button.grab_focus();await frames()
func finish_pause()->void:
	if paused:await key(KEY_ESCAPE)
	await frames()
func device_boundary(device:int)->void:
	Input.joy_connection_changed.emit(device,false);Input.joy_connection_changed.emit(device,true)
func run()->void:
	audit="--audit-lifecycle-original" in OS.get_cmdline_user_args()
	var f:=Fixture.new();f.scene_file_path="res://scenes/descent_next_gen.tscn";root.add_child(f);current_scene=f;await frames()
	nav=root.get_node("ModeNavigation");settings=root.get_node("PlayerSettings")
	if not is_instance_valid(nav.controller_menu):
		check(InputMap.action_get_events("ui_accept").all(func(e):return not e is InputEventJoypadButton),"no global controller ui_accept mapping")
		await pause_for_test();await joy(JOY_BUTTON_A);await joy(JOY_BUTTON_B);check(paused and nav.pause_panel.visible,"default/negative leaves controller A/B original")
		await key(KEY_ENTER);check(not paused,"original keyboard resume retained")
		check(nav.controller_menu==null and InputMap.action_get_events("ui_cancel").all(func(e):return not e is InputEventJoypadButton),"no adapter or global ui_cancel mapping in default/negative")
		print("CONTROLLER LIFECYCLE QA %d assertions, %d failures"%[checks,failures]);quit(int(failures>0));return
	await pause_for_test();check(paused and nav.pause_panel.visible,"actual pause modal")
	var resume_count:=[0];nav.resume_button.pressed.connect(func():resume_count[0]+=1)
	await joy_edge(JOY_BUTTON_A,true);check(resume_count[0]==0 and paused,"held A cannot resume before release")
	# A release can be lost when the window is unfocused; the very next new
	# deliberate press must work without requiring an extra cancel/release.
	nav.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	await joy(JOY_BUTTON_A);expect_recovered(not paused and resume_count[0]==1,"first fresh A after window loss and missing release")
	await finish_pause();await pause_for_test()
	await joy_edge(JOY_BUTTON_A,true);nav.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	var count:int=resume_count[0];await joy_edge(JOY_BUTTON_A,false);check(paused and resume_count[0]==count,"stale A release after window loss never activates")
	await joy(JOY_BUTTON_A);check(not paused and resume_count[0]==count+1,"fresh A after swallowed stale release activates once")
	await finish_pause();await pause_for_test()
	await joy_edge(JOY_BUTTON_B,true);device_boundary(0);await joy_edge(JOY_BUTTON_B,false)
	expect_recovered(paused and nav.pause_panel.visible,"stale B release after disconnect/reconnect never resumes")
	await finish_pause();await pause_for_test()
	await joy_edge(JOY_BUTTON_A,true);device_boundary(0);nav.restart_button.grab_focus();nav.resume_button.grab_focus();await frames()
	count=resume_count[0];await joy(JOY_BUTTON_A);expect_recovered(not paused and resume_count[0]==count+1,"new deliberate A after disconnected held button without release")
	await finish_pause();await pause_for_test()
	# Other-device changes may not cancel the original device's valid hold.
	await joy_edge(JOY_BUTTON_A,true,0);device_boundary(1);count=resume_count[0];await joy_edge(JOY_BUTTON_A,false,0)
	check(not paused and resume_count[0]==count+1,"unrelated device reconnect preserves current valid hold")
	await pause_for_test();await joy_edge(JOY_BUTTON_A,true);device_boundary(0);await joy_edge(JOY_BUTTON_A,false,1)
	check(paused,"different-device stale release cannot accept")
	await joy_edge(JOY_BUTTON_A,false,0);expect_recovered(paused,"disconnected-device stale release still cannot accept")
	await finish_pause();await pause_for_test();await joy_edge(JOY_BUTTON_B,true);nav.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	await key(KEY_ESCAPE);await pause_for_test();await joy_edge(JOY_BUTTON_B,false);check(paused,"stale B after focus loss plus new modal cannot resume it")
	await finish_pause();await pause_for_test()
	await key(KEY_F12);await frames();var option:OptionButton=settings.controls["quality"]
	option.grab_focus();await joy(JOY_BUTTON_A);await frames();var popup:=option.get_popup()
	check(settings.panel.visible and popup.visible,"actual Settings quality PopupMenu opens")
	var ev_count:=[0];popup.window_input.connect(func(event:InputEvent):
		if event is InputEventJoypadButton:ev_count[0]+=1)
	var step:JoyButton=JOY_BUTTON_DPAD_UP if popup.get_focused_item()>=option.item_count-1 else JOY_BUTTON_DPAD_DOWN
	var chosen:int=option.selected;var first:int=popup.get_focused_item();await joy_edge(step,true);await frames()
	var held:int=popup.get_focused_item();check(held!=first and option.selected==chosen,"initial actual popup D-pad changes highlighted row only")
	nav.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	await joy(step);await frames();expect_recovered(popup.get_focused_item()!=held and option.selected==chosen,"fresh D-pad press after missing release changes row")
	check(ev_count[0]>=3,"actual embedded popup receives Joypad input edges")
	await joy(JOY_BUTTON_B);await frames();check(not popup.visible and settings.panel.visible,"popup B dismisses without changing selected quality")
	if settings.panel.visible:await key(KEY_ESCAPE)
	await finish_pause();await pause_for_test()
	# Fresh gameplay press outside modal must clear abandoned ownership and
	# remain an ordinary event rather than being swallowed by dead UI state.
	await joy_edge(JOY_BUTTON_A,true);nav.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT);await key(KEY_ESCAPE);await frames()
	f.gameplay_edges.clear();await joy(JOY_BUTTON_A)
	expect_recovered(f.gameplay_edges.size()==2,"fresh gameplay A after focus loss and modal close is not swallowed")
	check(not paused and not nav.pause_panel.visible,"no accidental gameplay re-pause or menu action")
	print("CONTROLLER_LIFECYCLE_WITNESS ",JSON.stringify(observed));print("CONTROLLER LIFECYCLE QA %d assertions, %d failures"%[checks,failures]);quit(int(failures>0))
