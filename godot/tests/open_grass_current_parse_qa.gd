extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
	var script:GDScript=load("res://scripts/descent.gd")
	if script==null or not script.can_instantiate():print("FAIL candidate descent script compile");quit(1);return
	print("PASS actual descent script can instantiate; no scene instantiated")
	quit()
