extends SceneTree
## Actual ordinary full tutorial legal input, fixed identical physics step schedule.
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	seed(9127)
	var lab:Node3D=load("res://scenes/tire_lab.tscn").instantiate();root.add_child(lab);await ticks(12)
	var expected:= "--review-quarry-source" in OS.get_cmdline_user_args() and "--review-quarry-compact-yard" in OS.get_cmdline_user_args()
	assert(lab.full_course and lab.arena.get_meta("quarry_source_preview_active",false)==expected)
	var expect_outer:=expected and "--review-quarry-measured-outer-ring" in OS.get_cmdline_user_args() and "--no-review-quarry-measured-outer-ring" not in OS.get_cmdline_user_args() and "--expect-invalid-outer" not in OS.get_cmdline_user_args()
	assert((lab.arena.find_child("MeasuredOuterSourceRingVisual",true,false)!=null)==expect_outer)
	lab.sliders["Aim (degrees)"].value=0.0;lab.sliders["Launch speed (m/s)"].value=9.0
	await ticks(150)
	assert(lab.score==0 and lab.arena.targets.all(func(t):return not t.counted and not t.touched))
	var input:=InputEventKey.new();input.pressed=true;input.keycode=KEY_SPACE;lab._unhandled_key_input(input)
	assert(lab.active)
	var checkpoints:Array=[];var ticks_elapsed:=0
	for i in 10000:
		await physics_frame;ticks_elapsed=i+1
		if i%120==0 or not lab.active:
			checkpoints.append([ticks_elapsed,LabTrace.vec(lab.center),lab.path_m,lab.contact_count,lab.knocked,lab.score,lab.section])
		if not lab.active:break
	var report:Dictionary={"active_source":expected,"active_outer":expect_outer,"seed":9127,"aim_deg":0,"launch_speed_mps":9,"ticks":ticks_elapsed,"path_m":lab.path_m,"elapsed":lab.elapsed,"peak_mps":lab.max_speed,"hits":lab.knocked,"contacts":lab.contact_count,"score":lab.score,"section":lab.section,"end":LabTrace.vec(lab.center),"terminal":lab.run_reason,"rest_seconds":lab.rest_time,"checkpoints":checkpoints,"still_active":lab.active}
	print("QUARRY_OUTER_LAUNCH ",JSON.stringify(report));var ok:bool=not lab.active and lab.knocked>=3 and lab.score>0 and lab.path_m>=125.0 and lab.run_reason=="physical_rest" and lab.rest_time>=lab.REST_SECONDS
	lab.queue_free();await process_frame;quit(0 if ok else 1)
