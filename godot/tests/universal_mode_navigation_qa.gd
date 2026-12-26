extends SceneTree
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func key(k:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=k
	e.pressed=true
	Input.parse_input_event(e)
	await process_frame
	e=InputEventKey.new()
	e.keycode=k
	Input.parse_input_event(e)
	await process_frame
func snapshot(scene:Node)->Dictionary:
	# Only actual game state/career progress counters; rendering/camera time
	# can legitimately differ from an unpaused tick. No fixture scores.
	var result:Dictionary={}
	for k in ["state","phase","outcome","running","active","stage_score","campaign_score","score","bowling_score","curling_score","shot","shots","attempt","launches","score_base","score_final"]:
		if k in scene:
			var v:Variant=scene.get(k)
			result[k]=v.duplicate(true) if v is Array or v is Dictionary else v
	return result
func initial_ready(scene:Node,index:int)->bool:
	match index:
		0,11:return scene.get("state")=="READY"
		1:return scene.get("phase")=="PLANNING"
		2,3,6,7,8,9,10:return int(scene.get("state"))==0
		4:return not bool(scene.get("running"))
		5:return scene.get("outcome")=="READY" and not bool(scene.get("active"))
	return false
func run()->void:
	change_scene_to_file("res://scenes/descent.tscn")
	await scene_changed
	await process_frame
	await process_frame
	var nav:=root.get_node("ModeNavigation")
	check(nav.main_menu_button.visible and not paused and nav.hub.cards.size()==12,"Visible persistent Main Menu and twelve actual mode cards")
	check(initial_ready(current_scene,0),"Actual career READY entry")
	var original:=current_scene
	nav.main_menu_button.pressed.emit()
	check(paused and nav.hub.visible,"Clickable Main Menu opens mode selection and pauses")
	nav.hub.cards[0].pressed.emit()
	check(not paused and not nav.hub.visible and current_scene==original,"Selecting current mode resumes without resetting")
	for i in range(1,TireModeHub.MODES.size()):
		nav.main_menu_button.pressed.emit()
		nav.hub.cards[i].pressed.emit()
		await scene_changed
		await process_frame
		await process_frame
		var path:String=TireModeHub.MODES[i][4]
		if path==FreeExplorePlacement.SCENE:
			current_scene.exploration_panel.close();await process_frame
		check(current_scene.scene_file_path==path and nav.main_menu_button.visible and not paused,"Reachable mode with Main Menu: "+path)
		var before:=current_scene
		check(initial_ready(before,i),"Actual mode starts in usable READY/AIM/PLANNING state "+str(i))
		var prior:=snapshot(before)
		await key(KEY_ESCAPE)
		check(nav.pause_panel.visible and paused,"Escape opens pause from mode "+str(i))
		check(root.gui_get_focus_owner()==nav.resume_button,"Pause focus lands on Resume "+str(i))
		nav.choose_button.grab_focus()
		await key(KEY_F12)
		var settings:=root.get_node("PlayerSettings")
		check(settings.panel.visible and paused and snapshot(before)==prior,"Settings pauses actual mode and preserves state/score "+str(i))
		await key(KEY_ESCAPE)
		check(not settings.panel.visible and nav.pause_panel.visible and paused and root.gui_get_focus_owner()==nav.choose_button,"Settings back restores actual mode pause focus "+str(i))
		nav.resume_button.pressed.emit()
		check(not paused and current_scene==before,"Resume preserves current scene "+str(i))
		await key(KEY_F8)
		check(nav.hub.visible and paused,"F8 opens mode selection from mode "+str(i))
		await key(KEY_ESCAPE)
		check(not nav.hub.visible and not paused and current_scene==before,"Escape closes mode selection without reset "+str(i))
		await key(KEY_F8)
		nav.hub.cards[i].pressed.emit()
		check(not paused and current_scene==before and snapshot(before)==prior,"Same-mode actual card preserves real state and score "+str(i))
		check(nav.main_menu_button.visible and not paused,"Main Menu remains visible after closing overlay "+str(i))
	nav.main_menu_button.pressed.emit()
	nav.hub.cards[0].pressed.emit()
	await scene_changed
	await process_frame
	check(current_scene.scene_file_path=="res://scenes/descent.tscn" and not paused,"Return directly to campaign after visiting all modes")
	nav.main_menu_button.pressed.emit()
	nav.hub.cards[1].pressed.emit()
	await scene_changed
	await process_frame
	var avalanche:=current_scene
	avalanche.begin(true)
	Engine.time_scale=0.25
	await key(KEY_ESCAPE)
	check(paused and nav.pause_panel.visible,"Escape pauses active avalanche")
	nav.choose_button.pressed.emit()
	nav.hub.cards[2].pressed.emit()
	await scene_changed
	await process_frame
	check(current_scene.scene_file_path=="res://scenes/tire_bowling.tscn" and not paused and Engine.time_scale==1.0,"Direct mode-to-mode switch clears slow motion and pause")
	var bowling_id:=current_scene.get_instance_id()
	await key(KEY_ESCAPE)
	nav.restart_button.pressed.emit()
	await scene_changed
	await process_frame
	check(current_scene.scene_file_path=="res://scenes/tire_bowling.tscn" and current_scene.get_instance_id()!=bowling_id and not paused,"Explicit restart reloads same mode")
	await key(KEY_ESCAPE)
	await key(KEY_F12)
	var settings:=root.get_node("PlayerSettings")
	check(paused and settings.panel.visible,"Settings layered over pause")
	await key(KEY_ESCAPE)
	check(paused and not settings.panel.visible and nav.pause_panel.visible,"Escape closes settings but keeps underlying pause")
	await key(KEY_F8)
	check(paused and nav.hub.visible and not nav.pause_panel.visible,"F8 from pause opens mode selection directly")
	await key(KEY_ESCAPE)
	check(not paused and not nav.pause_panel.visible and not nav.hub.visible,"Escape resumes after mode selection")
	change_scene_to_file("res://scenes/descent_next_gen.tscn")
	await scene_changed
	await process_frame
	nav.main_menu_button.pressed.emit()
	nav.hub.cards[1].pressed.emit()
	await scene_changed
	await process_frame
	nav.main_menu_button.pressed.emit()
	nav.hub.cards[0].pressed.emit()
	await scene_changed
	await process_frame
	check(current_scene.scene_file_path=="res://scenes/descent_next_gen.tscn","Mode menu preserves next-gen campaign route")
	print("UNIVERSAL NAVIGATION QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
