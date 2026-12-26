extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ",message)
	else:
		failures += 1
		push_error("FAIL "+message)

func ticks(count: int) -> void:
	for i in count:
		await physics_frame

func _run() -> void:
	var model := TireMesh.build(0.4,0.25,40,12)
	var data := model.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var edges := {}
	for i in range(0,indices.size(),3):
		for j in 3:
			var a := indices[i+j]
			var b := indices[i+(j+1)%3]
			var key := Vector2i(mini(a,b),maxi(a,b))
			edges[key] = int(edges.get(key,0))+1
	check(vertices.size()==480 and indices.size()==2880,"soft mesh vertex/triangle counts")
	check(edges.values().all(func(n: int): return n==2),"closed manifold: every edge shared by two triangles")
	var scene := load("res://scenes/tire_lab.tscn") as PackedScene
	var lab = scene.instantiate()
	lab.full_course=false # explicitly test the preserved compact physics lesson
	root.add_child(lab)
	await ticks(3)
	check(lab.arena.targets.size()==27,"27 destructible targets instantiated")
	check(lab.camera.current,"main camera active")
	check(ProjectSettings.get_setting("physics/3d/physics_engine")=="Jolt Physics","Jolt physics selected")
	await ticks(180)
	check(lab.arena.targets.all(func(t): return not t.counted),"targets remain stable before launch")
	# Route the same keyboard path that the playable build uses.
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	lab._unhandled_key_input(key)
	await ticks(5)
	check(lab.tire is RigidBody3D and lab.active,"Space starts hybrid run")
	var hybrid_start: float = lab.center.x
	await ticks(450)
	print("HYBRID center=",lab.center," speed=",lab.max_speed," score=",lab.score)
	check(lab.center.x>hybrid_start+5.0,"hybrid traverses ramp")
	check(lab.score>0 and lab.knocked>0,"launch knocks targets and scores")
	check(lab.score==lab.knocked*100,"one score per displaced target")
	lab.reset_trial()
	await ticks(5)
	check(lab.score==0 and lab.knocked==0 and lab.arena.targets.size()==27,"reset restores trial")
	for index in 5:
		lab._set_tire(index)
		lab.launch()
		await ticks(5)
		check(lab.tire is RigidBody3D and is_equal_approx(lab.tire.mass,float(TireSpec.SPECS[index].mass)),"tire %d creates expected rigid mass"%index)
	lab._set_tire(0)
	lab._set_soft(true)
	lab.launch()
	await ticks(5)
	print("SOFT early center=",lab.center," extent=",lab.soft_extent," position=",lab.tire.global_position)
	check(lab.tire is SoftBody3D and lab.soft_point_count==480,"soft model initializes 480 simulated vertices")
	var soft_start: Vector3 = lab.center
	await ticks(400)
	print("SOFT center=",lab.center," extent=",lab.soft_extent," speed=",lab.max_speed," score=",lab.score)
	check(lab.center.is_finite() and lab.soft_extent.is_finite(),"soft simulation finite")
	check(lab.center.distance_to(soft_start)>1.0,"soft model responds to impulse")
	check(lab.soft_extent.length()>0.1 and lab.soft_extent.length()<4.0,"soft mesh remains bounded")
	# Extreme pressure is intentionally outside the HUD range. The lab must
	# remove an unstable body instead of leaving it in the arena.
	lab.pressure = 10.0
	lab.stiffness = 1.0
	lab._set_soft(true)
	lab.launch()
	await ticks(60)
	print("unstable trial: ",lab.outcome," extent=",lab.soft_extent," active=",lab.active)
	check(not lab.active and lab.tire == null and lab.outcome.begins_with("SOFT TRIAL ABORTED"),"unstable soft trial aborts and removes physics body")
	lab.pressure = 0.30
	lab.stiffness = 0.85
	lab.launch()
	await ticks(15)
	check(lab.active and lab.tire is SoftBody3D,"relaunch after aborted soft trial recovers")
	lab._set_soft(false)
	lab._set_quality(false)
	check(not lab.arena.environment.ssr_enabled and not lab.arena.environment.volumetric_fog_enabled,"low quality disables costly effects")
	lab._set_quality(true)
	check(lab.arena.environment.ssr_enabled,"high quality restores SSR")
	lab.camera.cycle()
	check(lab.camera.view==LabCamera.View.CHASE,"camera cycle")
	lab._set_slow(true)
	check(is_equal_approx(Engine.time_scale,0.3),"slow motion")
	lab._set_slow(false)
	lab._set_debug(true)
	await process_frame
	check(lab.debug_mesh.visible,"debug overlay enabled")
	var panel: Control = lab.launch_button.get_parent().get_parent()
	print("HUD panel=",panel.get_global_rect()," viewport=",root.get_visible_rect())
	check(root.get_visible_rect().encloses(panel.get_global_rect()),"controls fit viewport at configured size")
	check(root.get_visible_rect().encloses(lab.metrics_label.get_global_rect()),"metrics fit viewport at configured size")
	lab.queue_free()
	await process_frame
	print("RESULT: ",failures," failures")
	quit(0 if failures==0 else 1)
