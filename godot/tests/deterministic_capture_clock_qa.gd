extends SceneTree
# Headless actual scheduler/physics witness only, no raster or movie.
const Clock=preload("res://tests/deterministic_capture_clock.gd")
class PhysicalWitness extends Node:
	var ticks:=0
	func _physics_process(_dt:float)->void:ticks+=1
class AfterProcess extends Node:
	signal post
	var capture:=false
	var shot_frame:=0
	func _process(_delta:float)->void:
		if capture:
			shot_frame+=1
			# Actual engine slow ramp then resume; change after process clock
			# has already received the preceding frame's real scale.
			Engine.time_scale=lerpf(1.,.3,smoothstep(0.,6.,float(shot_frame))) if shot_frame<8 else (lerpf(.3,1.,smoothstep(100.,128.,float(shot_frame))) if shot_frame>100 else .3)
			if shot_frame in [12,70,120]:OS.delay_msec(300)
		post.emit()
var checks:=0
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;failed+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func run()->void:
	var invalid:bool="--expect-invalid-clock" in OS.get_cmdline_user_args()
	var node:=PhysicalWitness.new();root.add_child(node)
	var post:=AfterProcess.new();post.process_priority=100;post.process_mode=Node.PROCESS_MODE_ALWAYS;root.add_child(post)
	var body:=RigidBody3D.new();var shape:=CollisionShape3D.new();var sphere:=SphereShape3D.new();sphere.radius=.3;shape.shape=sphere;body.add_child(shape);root.add_child(body);body.position=Vector3(0,20,0)
	var base_jitter:=Engine.physics_jitter_fix
	var clock:=Clock.new()
	check(clock.begin() and Engine.physics_jitter_fix==0.0,"editor QA clock overrides engine jitter only during scope")
	paused=true
	var start_y:=body.position.y
	for i in Clock.WARM_LIMIT:
		await process_frame
		var witness:=clock.sample_process(node)
		await post.post
		clock.complete_frame(witness,true)
		if clock.ready():break
	check(absf(body.position.y-start_y)<.01,"actual physics body held during paused preflight")
	if invalid:
		check(not clock.ready(),"actual non-30fps scheduler must not qualify")
		clock.restore();check(is_equal_approx(Engine.physics_jitter_fix,base_jitter),"restore original jitter on rejected exit")
		print("CLOCK_INVALID_RAW ",JSON.stringify(clock.snapshot()))
		quit(int(failed>0));return
	check(clock.ready() and clock.warm_count>=3,"three consecutive actual 30fps process and four-tick intervals")
	var before_ticks:=node.ticks;var start_pos:=body.position
	paused=false;post.capture=true
	for i in 150:
		await process_frame
		var witness:=clock.sample_process(node)
		await post.post
		clock.complete_frame(witness,false)
	post.capture=false
	check(clock.complete(150),"150 actual distinct process frames, measured 5 seconds and exact 600 scheduler ticks")
	check(node.ticks-before_ticks==600 and body.position.y<start_pos.y-1.0,"actual running physics node ticks 600 and real rigid body moves")
	var scaled:=0.0;var min_scale:=1.0;var max_delta_error:=0.;
	for r in clock.frames:
		scaled+=r.actual_scaled_delta;min_scale=minf(min_scale,r.actual_step_scale);max_delta_error=maxf(max_delta_error,absf(r.actual_unscaled_delta-Clock.STEP))
	check(min_scale<=.3 and scaled<5.0 and is_equal_approx(Engine.time_scale,1.0),"actual scaled simulation slows and resumes without changing capture cadence")
	clock.restore()
	check(is_equal_approx(Engine.physics_jitter_fix,base_jitter),"restore original jitter on success")
	print("CLOCK_ACTUAL_SUMMARY ",JSON.stringify({"warmup":clock.warm_count,"frames":clock.frames.size(),"unscaled_seconds_measured":clock.cumulative_unscaled,"scheduler_ticks":clock.cumulative_ticks,"actual_physical_node_ticks":node.ticks-before_ticks,"actual_scaled_seconds":scaled,"min_scale":min_scale,"max_delta_error_s":max_delta_error,"body_start_y":start_pos.y,"body_end_y":body.position.y,"restored_jitter":Engine.physics_jitter_fix,"first":clock.frames.front(),"last":clock.frames.back()}))
	print("CLOCK ACTUAL QA ",checks," checks, ",failed," failures")
	quit(int(failed>0))
