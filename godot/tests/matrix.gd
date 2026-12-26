extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func ticks(n: int) -> void:
	for _i in n:
		await physics_frame

func _run() -> void:
	var lab = (load("res://scenes/tire_lab.tscn") as PackedScene).instantiate()
	lab.full_course=false # explicitly test the preserved compact physics lesson
	root.add_child(lab)
	print("model,tire,speed,aim_deg,score,knocked,travel_m,vertical_extent,shape_retention,outcome,result")
	for mode in [false,true]:
		lab._set_soft(mode)
		for index in 5:
			lab._set_tire(index)
			var spec: Dictionary = TireSpec.SPECS[index]
			var settings := [[9.0,0.0]] if mode else [[2.0,-12.0],[9.0,0.0],[16.0,12.0]]
			for params in settings:
				lab.speed = params[0]
				lab.aim = deg_to_rad(params[1])
				lab.reset_trial()
				await ticks(180)
				lab.launch()
				var start: Vector3 = lab.center
				await ticks(480)
				var travel: float = lab.center.distance_to(start)
				var retention: float = lab.soft_extent.y/(2.0*float(spec.radius)) if mode else 1.0
				var valid: bool = lab.center.is_finite() and lab.soft_extent.is_finite() and lab.score == lab.knocked*100 and lab.knocked <= 27 and travel > 0.1
				if not mode and not valid:
					failures += 1
				var result := "PASS" if valid else "FAIL"
				if mode:
					result = "EXPERIMENTAL_SHAPE_FAIL" if not valid or retention < 0.60 or lab.outcome.begins_with("SOFT TRIAL ABORTED") else "EXPERIMENTAL_SHAPE_PASS"
				print("%s,%s,%.1f,%.1f,%d,%d,%.3f,%.3f,%.3f,%s,%s"%["soft" if mode else "hybrid",spec.name,lab.speed,rad_to_deg(lab.aim),lab.score,lab.knocked,travel,lab.soft_extent.y,retention,lab.outcome,result])
	lab.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
