extends SceneTree
## Actual source widget assembly only; no real touch, game solver or render.
var fails:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:fails+=1
	print("PASS " if ok else "FAIL ",label)
func run()->void:
	var args:=OS.get_cmdline_user_args();var settings:=root.get_node("PlayerSettings")
	if args.has("--seed-copy-on") or args.has("--seed-copy-off") or args.has("--seed-copy-blocked"):
		var save_on:=not args.has("--seed-copy-off")
		check(settings.set_experimental_value("touch_first_controls",true),"actual existing touch dependency preference")
		check(settings.set_experimental_value("touch_copy_review",save_on),"actual independent copy UI setter")
		if args.has("--seed-copy-blocked"):check(settings.set_experimental_value("touch_first_controls",false),"disable dependency without clearing copy preference")
		check(settings.experimental_persistence_snapshot().config_matches_preferences,"actual ConfigFile")
		print("TOUCH COPY SAVED ",FileAccess.get_sha256("user://tirechaos-settings.cfg"));quit(1 if fails else 0);return
	var on:=args.has("--expect-copy-on");var prior_touch:=args.has("--expect-touch-on")
	var spec:=ExperimentalFeatures.find(&"touch_copy_review")
	check(spec!=null and not spec.default_on and settings.experimental_controls.has("touch_copy_review"),"typed independent default OFF UI option")
	check(ExperimentalFeatures.runtime_requested(&"touch_first_controls")==prior_touch,"actual existing touch dependency")
	check(ExperimentalFeatures.runtime_requested(&"touch_copy_review")==on and TouchCopyReview.active()==on,"effective touch-only dependency/negative")
	var st:Dictionary=settings.experimental_snapshot()["touch_copy_review"]
	check(bool(st.dependency_blocked)==(not prior_touch) and bool(st.runtime_effective)==on,"actual UI dependency/effective")
	if args.has("--expect-saved-copy-on") or args.has("--expect-saved-copy-off"):
		var want:=args.has("--expect-saved-copy-on");var cfg:=ConfigFile.new()
		check(cfg.load("user://tirechaos-settings.cfg")==OK and cfg.get_value("experimental","touch_copy_review",not want)==want and settings.experimental_values["touch_copy_review"]==want,"actual saved bool survives CLI")
		print("TOUCH COPY SAVED RESTART ",FileAccess.get_sha256("user://tirechaos-settings.cfg"))
	var nav:=root.get_node_or_null("ModeNavigation");check(is_instance_valid(nav),"actual navigation autoload")
	if is_instance_valid(nav):
		check(nav.main_menu_button.text==("☰  MAIN MENU" if on else "☰  MAIN MENU  [F8]"),"actual main menu text")
		check(nav.resume_button.text==("RESUME" if on else "RESUME  [Esc]") and nav.choose_button.text==("MAIN MENU / MODE SELECTION" if on else "MAIN MENU / MODE SELECTION  [F8]"),"actual pause text")
		check(nav.hub.back_button.text==("RETURN TO GAME" if on else "RETURN TO GAME   [ESC]"),"actual hub return text")
		check(nav.main_menu_button.pressed.is_connected(Callable(nav,"open_modes")) and nav.resume_button.pressed.is_connected(Callable(nav,"resume")) and nav.choose_button.pressed.is_connected(Callable(nav,"open_modes")),"existing authoritative callbacks")
		if prior_touch:check(is_instance_valid(nav.touch_review) and nav.touch_review._action_toggle.text=="TOUCH ACTIONS","existing binder toggle exact")
	var old:="A/D aim · W/S power · Q/E line · ESC pause"
	check(TouchCopyReview.trial_hint(true,false,true,false,true,true,"LAUNCH ▶")==("DRAG AIM/POWER · +/- LINE" if on else old),"actual offset trial copy")
	check(TouchCopyReview.trial_hint(true,false,false,false,true,true,"LAUNCH ▶")==("DRAG AIM/POWER · TAP LAUNCH" if on else old),"Golf no offset")
	check(TouchCopyReview.trial_hint(true,false,true,true,true,true,"LAUNCH ▶")==("DRAG AIM/POWER · +/- LINE · LOFT" if on else old),"Ring loft")
	check(TouchCopyReview.trial_hint(true,false,true,false,false,true,"LAUNCH ▶")==("SET AIM/POWER · LINE" if on else old),"fallback no custom dial")
	check(TouchCopyReview.trial_hint(true,false,true,false,true,false,"LAUNCH ▶")==("SELECT A COMPATIBLE TIRE" if on else old),"invalid tire no launch claim")
	check(TouchCopyReview.trial_hint(false,true,true,false,true,false,"IN PLAY")==("TOUCH ACTIONS: CAMERA / PAUSE" if on else old),"running existing sheet")
	for action in ["NEXT ▶","NEXT SHOT","RETRY COURSE","CONTINUE ▶","PLAY AGAIN"]:
		check(TouchCopyReview.trial_hint(false,false,true,false,true,false,action)==("TAP "+action.replace(" ▶","") if on else old),"result actual label "+action)
	var dock:=GolfTimingHUD.new();root.add_child(dock);dock.configure(-12.,12.,3.,14.,-2.1,2.1,true)
	check(dock.set_button.text==("TAP TO LAUNCH ▶" if on else "LAUNCH SET POWER"),"actual direct action")
	var style:=dock.set_button.get_theme_stylebox("normal") as StyleBoxFlat
	check(style!=null and style.bg_color==(Color("#254958") if on else GolfTimingHUD.PANEL),"actual direct positive contrast/OFF exact")
	check(dock.charge_button.text=="HOLD TO\nCHARGE","existing orange hold action")
	check(dock.phase_label.text==("SET AIM + POWER" if on else "SET YOUR LINE"),"actual READY phase label")
	check(dock.set_button.pressed.is_connected(Callable(dock,"_manual_launch")) and dock.charge_button.button_down.is_connected(Callable(dock,"_begin_charge")) and dock.charge_button.button_up.is_connected(Callable(dock,"_release_charge")),"actual existing source launch callbacks")
	# Direct signals are source component proof only, never actual finger input.
	var launches:Array[int]=[0];dock.launch_requested.connect(func():launches[0]+=1)
	dock.set_button.pressed.emit();check(launches[0]==1,"actual existing direct callback emits once")
	dock.charge_button.button_down.emit();check(dock.charging and dock.charge_button.text=="RELEASE\nTO LAUNCH" and dock.set_button.disabled,"actual charge state/guard")
	dock.charge_button.button_up.emit();check(not dock.charging and launches[0]==2 and dock.charge_button.text=="HOLD TO\nCHARGE","actual existing release callback emits once")
	dock.set_launch_enabled(false);dock.set_button.pressed.emit();check(launches[0]==2 and dock.set_button.disabled,"actual disabled launch guard")
	dock.queue_free();await process_frame
	print("TOUCH COPY SOURCE WIDGET ONLY ",checks-fails,"/",checks," (not actual input, Browser, physical or layout acceptance)");quit(1 if fails else 0)
