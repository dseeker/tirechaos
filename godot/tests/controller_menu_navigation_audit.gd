extends SceneTree
## Actual input to all installed mode scenes, no fake controller events forwarded to gameplay.
var checks:=0
var fails:=0
var blocked:=0
var audit:=true
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;fails+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func joy_edge(code:JoyButton,pressed:bool)->void:
	var e:=InputEventJoypadButton.new();e.device=0;e.button_index=code;e.pressed=pressed;e.pressure=1. if pressed else 0.;root.push_input(e,true);await process_frame
func joy(code:JoyButton)->void:
	await joy_edge(code,true);await joy_edge(code,false)
func key(code:Key)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;root.push_input(e,true);await process_frame
func frames(n:=3)->void:
	for i in n:await process_frame
func snapshot(scene:Node)->Dictionary:
	var result:Dictionary={}
	for k in ["state","phase","outcome","running","active","stage_score","campaign_score","score","bowling_score","curling_score","shot","shots","attempt","launches","score_base","score_final"]:
		if k in scene:
			var v:Variant=scene.get(k)
			result[k]=v.duplicate(true) if v is Array or v is Dictionary else v
	return result
func observe(ok:bool,label:String)->void:
	if not ok:blocked+=1
	print(("SUPPORTED " if ok else "BLOCKED ")+label)
func run()->void:
	audit="--audit-original" in OS.get_cmdline_user_args()
	var nav:=root.get_node("ModeNavigation");var settings:=root.get_node("PlayerSettings")
	print("CONTROLLER_INPUT_MAP ",InputMap.action_get_events("ui_accept")," CANCEL ",InputMap.action_get_events("ui_cancel"))
	for i in TireModeHub.MODES.size():
		var path:String=TireModeHub.MODES[i][4]
		var result:=change_scene_to_file(path);check(result==OK,"actual mode loaded "+path);if result!=OK:continue
		await scene_changed;await frames(2)
		if path==FreeExplorePlacement.SCENE:current_scene.exploration_panel.close();await frames()
		var old:=current_scene;var state:=snapshot(old)
		await joy(JOY_BUTTON_A);await joy(JOY_BUTTON_B);await frames()
		check(current_scene==old and not paused and snapshot(old)==state,"A/B outside menu has no gameplay/score action "+path)
		await key(KEY_ESCAPE);check(nav.pause_panel.visible and paused and root.gui_get_focus_owner()==nav.resume_button,"actual pause opens ready focus "+path)
		await joy(JOY_BUTTON_DPAD_DOWN);check(root.gui_get_focus_owner()==nav.restart_button,"actual D-pad traverses pause buttons "+path)
		await joy(JOY_BUTTON_DPAD_UP);check(root.gui_get_focus_owner()==nav.resume_button,"actual D-pad restores Resume "+path)
		await joy(JOY_BUTTON_A);var a_resume:bool=not paused and not nav.pause_panel.visible
		observe(a_resume,"controller A resumes pause "+path)
		if audit:check(not a_resume,"original A actually blocked "+path)
		else:check(a_resume,"candidate A resumes "+path)
		if paused:await key(KEY_ESCAPE)
		await key(KEY_F8);check(nav.hub.visible and paused,"actual hub focus ready "+path)
		nav.hub.cards[i].grab_focus();await joy(JOY_BUTTON_A);var a_mode:bool=not paused and not nav.hub.visible and current_scene==old
		observe(a_mode,"controller A selects same actual mode "+path)
		check(a_mode!=audit,"expected actual same-mode A outcome "+path)
		if nav.hub.visible:await key(KEY_ESCAPE)
		await key(KEY_F8);await joy(JOY_BUTTON_B);var b_mode:bool=not paused and not nav.hub.visible
		observe(b_mode,"controller B returns from mode hub "+path)
		check(b_mode!=audit,"expected actual hub B outcome "+path)
		if nav.hub.visible:await key(KEY_ESCAPE)
		await key(KEY_ESCAPE);await key(KEY_F12);check(settings.panel.visible and paused,"actual settings over pause "+path)
		settings.return_button.grab_focus();await joy(JOY_BUTTON_A);var a_setting:bool=not settings.panel.visible and nav.pause_panel.visible and paused
		observe(a_setting,"controller A selects Settings Return "+path);check(a_setting!=audit,"expected actual Settings A outcome "+path)
		if settings.panel.visible:await key(KEY_ESCAPE)
		await key(KEY_F12);await joy(JOY_BUTTON_B);var b_setting:bool=not settings.panel.visible and nav.pause_panel.visible and paused
		observe(b_setting,"controller B backs out of Settings "+path);check(b_setting!=audit,"expected actual Settings B outcome "+path)
		if settings.panel.visible:await key(KEY_ESCAPE)
		await joy(JOY_BUTTON_B);var b_pause:bool=not nav.pause_panel.visible and not paused
		observe(b_pause,"controller B resumes pause "+path);check(b_pause!=audit,"expected actual pause B outcome "+path)
		if paused:await key(KEY_ESCAPE)
		check(current_scene==old and not paused and snapshot(old)==state,"all actual controller/menu navigation preserves mode/score "+path)
		print("CONTROLLER_MODE_WITNESS ",JSON.stringify({"path":path,"A_resume":a_resume,"A_same_mode":a_mode,"B_hub":b_mode,"A_settings_return":a_setting,"B_settings":b_setting,"B_pause":b_pause,"before":state,"after":snapshot(old)}))
	print("CONTROLLER MENU AUDIT %d assertions, %d failures; blocked actions %d"%[checks,fails,blocked]);quit(1 if fails>0 else 0)
