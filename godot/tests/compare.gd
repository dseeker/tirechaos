extends SceneTree

# Fixed-tick comparative lab probe (not a rendering or cross-platform benchmark).
func _initialize() -> void:
	call_deferred("_run")

func ticks(count: int) -> void:
	for i in count:
		await physics_frame

func _run() -> void:
	var scene := load("res://scenes/tire_lab.tscn") as PackedScene
	var lab = scene.instantiate()
	lab.full_course=false # explicitly test the preserved compact physics lesson
	root.add_child(lab)
	await ticks(5)
	print("trial,model,stiffness,pressure,elapsed_s,x_m,score,peak_mps,extent_x_m,extent_y_m,extent_z_m,outcome")
	for trial in 3:
		for config in [
			[false,0.85,0.3],
			[true,0.85,0.3],
			[true,1.0,1.5],
			[true,1.0,10.0],
			[true,1.0,50.0],
		]:
			lab.stiffness = config[1]
			lab.pressure = config[2]
			lab._set_soft(config[0])
			await ticks(180)
			lab.launch()
			await ticks(480)
			var extent: Vector3 = lab.soft_extent
			print("%d,%s,%.2f,%.2f,%.3f,%.3f,%d,%.3f,%.3f,%.3f,%.3f,%s" % [trial+1,"soft" if config[0] else "hybrid",config[1],config[2],lab.elapsed,lab.center.x,lab.score,lab.max_speed,extent.x,extent.y,extent.z,lab.outcome])
	lab.queue_free()
	await process_frame
	quit()
