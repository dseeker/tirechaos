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
		var sites:bool=Contract.matches(w)
		var hazards:bool=w.hazard_count==3+stage*7
		print(("PASS " if sites else "FAIL ")+"exact compact original and additional target identities for stage %d"%stage)
		print(("PASS " if hazards else "FAIL ")+"unchanged physical hazard count for stage %d"%stage)
		if not sites:failed+=1
		if not hazards:failed+=1
		root.remove_child(w)
		w.free()
		await process_frame
	print("COMPACT TARGET CONTRACT PROBE failures=",failed)
	quit(failed)
