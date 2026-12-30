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
	check(ExperimentalFeatures.touch_copy_query_number(0)==0 and ExperimentalFeatures.touch_copy_query_number(0.0)==0,"typed bridge negative")
	check(ExperimentalFeatures.touch_copy_query_number(1)==1 and ExperimentalFeatures.touch_copy_query_number(1.0)==1,"typed bridge positive")
	for invalid in [null,false,true,"1","0",-1,2,0.5]:
		check(ExperimentalFeatures.touch_copy_query_number(invalid)==-1,"unrecognized bridge value")
	var defaults:=ExperimentalFeatures.defaults()
	var old:Dictionary=defaults.duplicate()
	old.erase("touch_copy_review")
	old["touch_first_controls"]=false
	old["hud_motion_review"]=true
	var migrated:=ExperimentalFeatures.validate(old)
	check(not migrated["touch_copy_review"],"missing new key resolves OFF")
	check(not migrated["touch_first_controls"] and migrated["hud_motion_review"],"known legacy values retained")
	check(migrated.size()==old.size()+1,"exactly one new registry key")
	var settings:=root.get_node_or_null("PlayerSettings")
	check(is_instance_valid(settings),"settings autoload")
	if settings!=null:
		if "--expect-touch-copy-saved-off" in args or "--expect-touch-copy-saved-on" in args:
			var conf:=ConfigFile.new()
			check(conf.load(settings.SAVE_PATH)==OK,"read actual preseeded isolated settings")
			var saved_on:bool="--expect-touch-copy-saved-on" in args
			check(conf.has_section_key("experimental","touch_copy_review") and conf.get_value("experimental","touch_copy_review") is bool and conf.get_value("experimental","touch_copy_review")==saved_on,"actual stored choice unchanged")
			check(settings.experimental_values.get("touch_copy_review")==saved_on,"actual loaded choice")
			check(conf.get_value("experimental","hud_motion_review",false)==true and settings.experimental_values.get("hud_motion_review")==true,"prior explicit ON retained")
		elif "--expect-touch-copy-absent" in args:
			var conf:=ConfigFile.new()
			check(conf.load(settings.SAVE_PATH)==OK,"read actual preseeded old settings")
			check(not conf.has_section_key("experimental","touch_copy_review"),"no startup forced saved migration")
			check(settings.experimental_values.get("touch_copy_review")==false,"missing saved key remains OFF")
			check(conf.get_value("experimental","hud_motion_review",false)==true and settings.experimental_values.get("hud_motion_review")==true,"prior explicit ON retained")
	if OS.has_feature("web") and ("--expect-touch-copy-query-on" in args or "--expect-touch-copy-query-off" in args):
		var query_expected:bool="--expect-touch-copy-query-on" in args
		check(ExperimentalFeatures.cli_decision(&"touch_copy_review")==query_expected,"actual launch URL/CLI arbitration")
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
