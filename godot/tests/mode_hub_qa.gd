extends SceneTree
# Verify actual launch menu, all available independent game modes and return.
var checks:=0
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok:bool,label:String) -> void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1
func run() -> void:
	var game:Node3D=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await physics_frame
	var hub:TireModeHub=game.mode_hub
	check(is_instance_valid(hub) and not hub.visible,"Mode hub integrated into campaign and closed by default")
	hub.toggle()
	check(hub.visible and hub.cards.size()==11,"Eleven modes presented in scrollable actual menu")
	for i in hub.cards.size():
		var path:String=TireModeHub.MODES[i][4]
		var available:bool=ResourceLoader.exists(path)
		check(available and not hub.cards[i].disabled,"Mode is installed and selectable: "+path)
	hub.choose("res://scenes/descent.tscn")
	check(not hub.visible and current_scene==game,"Descent returns to current campaign rather than resetting")
	for i in range(1,TireModeHub.MODES.size()):
		var path:String=TireModeHub.MODES[i][4]
		hub.toggle()
		hub.choose(path)
		await scene_changed
		check(current_scene.scene_file_path==path,"Mode hub opened "+path)
		change_scene_to_file("res://scenes/descent.tscn")
		await scene_changed
		check(current_scene.scene_file_path=="res://scenes/descent.tscn","Campaign reload from standalone mode succeeds")
		hub=current_scene.mode_hub
	print("MODE HUB QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
