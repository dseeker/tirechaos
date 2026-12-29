extends SceneTree
## Actual Free Exploration world/atlas, ordinary input, no terrain placement.
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;fails+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func frames(n:=3)->void:
	for i in n:await process_frame
func joy(code:JoyButton)->void:
	for pressed in [true,false]:
		var e:=InputEventJoypadButton.new();e.device=0;e.button_index=code;e.pressed=pressed;e.pressure=1. if pressed else 0.;root.push_input(e,true);await process_frame
func key(code:Key)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;root.push_input(e,true);await process_frame
func run()->void:
	var audit:bool="--audit-original" in OS.get_cmdline_user_args()
	change_scene_to_file(FreeExplorePlacement.SCENE);await scene_changed;await frames(6)
	var scene:=current_scene;var panel:FreeExplorePanel=scene.exploration_panel
	if not panel.visible:await key(KEY_F7)
	check(panel.visible and scene.state=="READY","actual atlas open and physical tire READY")
	var pos:Vector3=scene.tire.position;var selected:String=scene.career.selected_id;var stage:int=scene.explore_stage_index();var prior:=panel.stage_picker.selected
	panel.stage_picker.open_button.grab_focus();await joy(JOY_BUTTON_A);await frames()
	check(is_instance_valid(panel.choice_overlay)!=audit,"actual A opens atlas nested mountain choice")
	if audit:await key(KEY_ENTER);await frames()
	check(is_instance_valid(panel.choice_overlay) and root.gui_get_focus_owner()==panel.choice_rows[prior],"actual nested choice starts on existing mountain")
	await joy(JOY_BUTTON_DPAD_DOWN if prior<panel.choice_rows.size()-1 else JOY_BUTTON_DPAD_UP);await frames()
	var focus:=root.gui_get_focus_owner();var index:int=panel.choice_rows.find(focus)
	check(index>=0 and index!=prior,"actual D-pad traverses nested list without changing mountain")
	await joy(JOY_BUTTON_A);await frames()
	check((not is_instance_valid(panel.choice_overlay) and panel.stage_picker.selected==index)!=audit,"actual A selects pending mountain only, not Load")
	if audit:await key(KEY_ENTER);await frames()
	check(panel.visible and panel.stage_picker.selected==index and scene.explore_stage_index()==stage and scene.tire.position==pos and scene.career.selected_id==selected,"pending choice cannot move actual tire, change physical world or equip")
	panel.tire_picker.open_button.grab_focus();await joy(JOY_BUTTON_A);await frames()
	if audit:await key(KEY_ENTER);await frames()
	check(is_instance_valid(panel.choice_overlay),"actual nested tire list open")
	await joy(JOY_BUTTON_B);await frames();check((not is_instance_valid(panel.choice_overlay) and panel.visible)!=audit,"actual B unwinds only nested atlas choice")
	if audit:await key(KEY_ESCAPE);await frames()
	await joy(JOY_BUTTON_B);await frames();check((not panel.visible)!=audit,"actual B closes atlas without confirming")
	if panel.visible:await key(KEY_ESCAPE);await frames()
	check(not panel.visible and scene.state=="READY" and scene.tire.position==pos and scene.career.selected_id==selected and scene.explore_stage_index()==stage,"actual scene unchanged after controller atlas navigation")
	print("CONTROLLER EXPLORE QA %d assertions, %d failures"%[checks,fails]);quit(1 if fails>0 else 0)
