extends SceneTree
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1
func key(k: Key) -> void:
	var e:=InputEventKey.new()
	e.keycode=k
	e.pressed=true
	Input.parse_input_event(e)
	await process_frame
	e=InputEventKey.new()
	e.keycode=k
	Input.parse_input_event(e)
	await process_frame
func run() -> void:
	change_scene_to_file("res://scenes/descent.tscn")
	await scene_changed
	for i in 6:
		await key(KEY_F1+i)
		check(current_scene.biome==i,"practice stage "+str(i+1))
	await key(KEY_M)
	check(current_scene.foley.muted,"M mutes rolling and impact Foley")
	await key(KEY_M)
	check(not current_scene.foley.muted,"M unmutes Foley")
	await key(KEY_F10)
	for i in 5: await process_frame
	check(current_scene.scene_file_path.ends_with("tire_lab.tscn"),"F10 opens industrial tutorial")
	await key(KEY_ESCAPE)
	for i in 5: await process_frame
	var nav:=root.get_node("ModeNavigation")
	check(nav.pause_panel.visible and paused,"Escape opens pause menu in tutorial")
	nav.choose_button.pressed.emit()
	nav.hub.cards[0].pressed.emit()
	await scene_changed
	check(current_scene.scene_file_path.ends_with("descent.tscn") and not paused,"Mode hub returns from tutorial to campaign")
	print("TRANSITION QA 11 assertions, ",failures," failures")
	quit(1 if failures>0 else 0)
