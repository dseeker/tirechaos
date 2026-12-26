extends SceneTree
# Actual per-mode result/navigation contract. Run each mode separately:
# godot --headless --path godot --fixed-fps 120 --script tests/navigation_result_states_qa.gd -- --nav-result-mode=2 --low-quality
# No force/position/score injection; one ordinary legal launch, including a
# deliberately low/off-angle mini-game attempt. Run in isolated user:// data.
var checks:=0
var failures:=0
var index:=2
var game:Node
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func key(k:Key)->void:
	var e:=InputEventKey.new();e.keycode=k;e.pressed=true;Input.parse_input_event(e)
	await process_frame
	e=InputEventKey.new();e.keycode=k;Input.parse_input_event(e)
	await process_frame
func snap()->Dictionary:
	var out:Dictionary={}
	for k in ["state","phase","outcome","active","running","score","stage_score","campaign_score","bowling_score","curling_score","score_base","score_final","shots","attempt","shot","launches","last_result","result","layout"]:
		if k in game:
			var v:Variant=game.get(k)
			out[k]=v.duplicate(true) if v is Array or v is Dictionary else v
	return out
func running()->bool:
	match index:
		0,11:return game.get("state")=="RUNNING"
		1:return game.get("phase") not in ["PLANNING","RESULTS"]
		4:return bool(game.get("running"))
		5:return bool(game.get("active"))
		_:return int(game.get("state"))==1
func result()->bool:
	match index:
		0,11:return game.get("state")=="RESULTS"
		1:return game.get("phase")=="RESULTS"
		4:return not bool(game.get("running")) and int(game.get("launches"))>0
		5:return not bool(game.get("active")) and game.get("outcome")!="READY"
		_:return int(game.get("state")) in [2,3]
func ready()->bool:
	match index:
		0,11:return game.get("state")=="READY"
		1:return game.get("phase")=="PLANNING"
		4:return not bool(game.get("running"))
		5:return not bool(game.get("active")) and game.get("outcome")=="READY"
		_:return int(game.get("state"))==0
func launch_once()->void:
	if index==1:
		game.begin(false)
		return
	if index in [2,3,6,7,8,9,10]:
		var power:Variant=game.get("power_slider")
		var aim:Variant=game.get("angle_slider")
		if is_instance_valid(power):power.value=power.min_value
		if is_instance_valid(aim):aim.value=aim.max_value*.65
	game.launch()
func overlay_probe(nav:Node,settings:Node,label:String)->void:
	var was_running:=running()
	await key(KEY_ESCAPE)
	var prior:=snap()
	check(paused and nav.pause_panel.visible and root.gui_get_focus_owner()==nav.resume_button,label+" opens actual pause with Resume focus")
	await key(KEY_F12)
	check(paused and settings.panel.visible and snap()==prior,label+" settings retains actual state/score")
	await key(KEY_ESCAPE)
	check(paused and nav.pause_panel.visible and not settings.panel.visible and root.gui_get_focus_owner()==nav.resume_button,label+" settings closes to exact underlying pause")
	await key(KEY_F8)
	check(paused and nav.hub.visible and not nav.pause_panel.visible,label+" pause reaches all destinations")
	await key(KEY_ESCAPE)
	check(not paused and not nav.hub.visible and current_scene==game and (running() if was_running else snap()==prior),label+" returns without resetting state/score")
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--nav-result-mode="):index=clampi(arg.trim_prefix("--nav-result-mode=").to_int(),0,11)
	var path:String=TireModeHub.MODES[index][4]
	change_scene_to_file(path);await scene_changed;await process_frame;await process_frame
	game=current_scene
	if index==11 and is_instance_valid(game.get("exploration_panel")):game.exploration_panel.close()
	await process_frame
	var nav:=root.get_node("ModeNavigation");var settings:=root.get_node("PlayerSettings")
	check(ready() and nav.main_menu_button.visible,"actual entered READY/AIM/PLANNING: "+path)
	await overlay_probe(nav,settings,"READY")
	launch_once()
	for i in 12:
		await physics_frame
		if running():break
	check(running(),"actual legal launch entered in-play")
	if not running():quit(2);return
	await overlay_probe(nav,settings,"RUNNING")
	var budget:=72000 if index==1 else (30000 if index in [0,11,6,10] else 6400)
	for i in budget:
		await physics_frame
		if result():break
	check(result(),"actual physics reached ordinary result within bounded time")
	if not result():quit(3);return
	print("ACTUAL MODE RESULT ",index," ",snap())
	await overlay_probe(nav,settings,"RESULT")
	# Existing actual mode controls: continue/retry/reset is never another
	# automatic launch from a completed result. Creator's editor is READY.
	match index:
		0:game.advance()
		11:game.explore_ready()
		1:game.reset_planning()
		4:pass
		5:game.reset_trial()
		_:game.advance()
	await process_frame;await process_frame
	if is_instance_valid(current_scene):game=current_scene
	check(ready() and not running(),"actual post-result continue/reset returns to playable READY")
	check(nav.main_menu_button.visible or index==11,"global navigation remains reachable after result")
	print("NAVIGATION ACTUAL RESULT QA mode=%d %d assertions, %d failures"%[index,checks,failures])
	quit(1 if failures>0 else 0)
