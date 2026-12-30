extends SceneTree
## Source/component qualification only. No real touch, scene, physical,
## renderer or saved profile qualification is implied by these checks.
var checks:=0
var failures:Array[String]=[]
var launches:=0

func _initialize()->void:
	call_deferred("_run")

func check(ok:bool,description:String)->void:
	checks+=1
	if not ok:failures.append(description)

func _run()->void:
	var args:=OS.get_cmdline_user_args()
	var expected:bool="--expect-touch-copy-positive" in args
	check(not ExperimentalFeatures.find(&"touch_copy_review").default_on,"default OFF")
	check(not ExperimentalFeatures.effective_requested(&"touch_copy_review",PackedStringArray(["--touch-copy-review","--no-touch-first-controls"])),"dependency OFF")
	check(not ExperimentalFeatures.effective_requested(&"touch_copy_review",PackedStringArray(["--touch-first-controls","--touch-copy-review","--no-touch-copy-review"])),"explicit negative wins")
	check(ExperimentalFeatures.effective_requested(&"touch_copy_review",PackedStringArray(["--touch-first-controls","--touch-copy-review"])),"explicit positive and dependency")
	check(TouchCopyReview.active()==expected,"actual session profile")
	check(TouchCopyReview.label("legacy","touch")==("touch" if expected else "legacy"),"legacy exact / positive words")
	var nav:=root.get_node_or_null("ModeNavigation")
	check(is_instance_valid(nav),"actual navigation autoload")
	if nav!=null:
		check(nav.main_menu_button.text==("☰  MAIN MENU" if expected else "☰  MAIN MENU  [F8]"),"actual main menu caption")
		check(nav.main_menu_button.pressed.get_connections().size()>0,"existing action connection")
	var hud:=GolfTimingHUD.new()
	root.add_child(hud)
	await process_frame
	hud.configure(-12.0,12.0,3.0,14.0,-2.1,2.1,true)
	hud.launch_requested.connect(func():launches+=1)
	check(hud.set_button.text==("TAP TO LAUNCH ▶" if expected else "LAUNCH SET POWER"),"actual direct launch")
	check(hud.charge_button.text=="HOLD TO\nCHARGE","original hold caption")
	check(hud.phase_label.text==("SET AIM + POWER" if expected else "SET YOUR LINE"),"actual ready timing copy")
	check(hud.set_button.pressed.get_connections().size()>0,"existing direct action connection")
	var normal:=hud.set_button.get_theme_stylebox("normal") as StyleBoxFlat
	check(normal!=null,"real direct style")
	if expected and normal!=null:check(normal.bg_color==Color("#254958"),"direct positive accent")
	hud.set_button.pressed.emit()
	check(launches==1,"one source signal")
	hud.set_launch_enabled(false)
	hud.set_button.pressed.emit()
	check(launches==1,"disabled source signal blocked")
	hud.set_launch_enabled(true)
	if expected:
		check(TouchCopyReview.trial_hint(true,false,false,false,true,true,"").contains("TAP LAUNCH"),"no invented Golf line")
		check(TouchCopyReview.trial_hint(true,false,true,true,true,true,"").contains("LOFT"),"real Ring loft")
		check(TouchCopyReview.trial_hint(true,false,false,false,false,false,"")=="SELECT A COMPATIBLE TIRE","incompatible tire no launch promise")
		check(TouchCopyReview.trial_hint(false,true,false,false,false,false,"")=="TOUCH ACTIONS: CAMERA / PAUSE","running phase")
		check(TouchCopyReview.trial_hint(false,false,false,false,false,false,"NEXT ▶")=="TAP NEXT","real result action")
	else:
		check(TouchCopyReview.trial_hint(true,false,false,false,false,true,"")=="A/D aim · W/S power · Q/E line · ESC pause","legacy footer exact")
	print(JSON.stringify({"kind":"touch_copy_source_component","expected":expected,"checks":checks,"failures":failures,"actual_touch":false,"actual_physics":false}))
	quit(0 if failures.is_empty() else 1)
