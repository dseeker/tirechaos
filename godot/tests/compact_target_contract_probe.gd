extends SceneTree
const Contract=preload("res://tests/compact_target_contract.gd")
func _initialize()->void: call_deferred("_run")
func _run()->void:
	var failed:=0
	for stage in 6:
		var w:=MountainWorld.new()
		root.add_child(w)
		w.build(stage,stage>=2)
		await process_frame
		if not Contract.matches(w):failed+=1
		if w.hazard_count!=3+stage*7:failed+=1
		root.remove_child(w)
		w.free()
		await process_frame
	print("COMPACT TARGET CONTRACT PROBE failures=",failed)
	quit(failed)
