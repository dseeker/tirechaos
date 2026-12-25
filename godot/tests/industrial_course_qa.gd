extends SceneTree
## Actual user-facing entry and real summit releases. No force/target/score
## manipulation during natural route. Separate explicit boundary probe below.
var lab:Node3D
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func natural(heading:float,speed:float)->Dictionary:
	lab.sliders["Aim (degrees)"].value=heading
	lab.sliders["Launch speed (m/s)"].value=speed
	await ticks(80)
	var input:=InputEventKey.new();input.pressed=true;input.keycode=KEY_SPACE
	lab._unhandled_key_input(input)
	var sections:Dictionary={}
	var lateral:Dictionary={}
	var moving_after_25:=false
	for i in 10000:
		await physics_frame
		sections[lab.section]=true
		for x in [25,75,125,175,225,275]:
			if lab.center.x>=x and not lateral.has(str(x)):lateral[str(x)]=lab.center.z
		if lab.elapsed>25.0 and lab.active and lab.current_speed>.6:moving_after_25=true
		if not lab.active:break
	var answer:Dictionary={"heading":heading,"speed":speed,"elapsed":lab.elapsed,"path_m":lab.path_m,"peak_mps":lab.max_speed,"hits":lab.knocked,"contacts":lab.contact_count,"score":lab.score,"sections":sections.keys(),"lateral":lateral,"reason":lab.run_reason,"end":LabTrace.vec(lab.center),"still_rolling_after_25":moving_after_25,"rest_seconds":lab.rest_time}
	print("INDUSTRIAL NATURAL ",JSON.stringify(answer))
	return answer
func run()->void:
	lab=load("res://scenes/tire_lab.tscn").instantiate()
	root.add_child(lab);await ticks(12)
	check(lab.full_course and lab.arena is IndustrialCourse and lab.select_course.selected==0,"ordinary Tire Lab entry defaults to expanded industrial course")
	check(lab.arena.targets.size()>=60 and IndustryLabels(lab.arena).size()==8,"many genuine physical targets in eight types")
	check(IndustrialCourse.MAX_X-IndustrialCourse.MIN_X>=300 and IndustrialCourse.HALF_WIDTH*2>=70,"340m × 76m open five-section terrain")
	check(lab.camera.far>=500 and lab.sliders["Aim (degrees)"].max_value>=35,"long camera and wider heading selection")
	# Actual terrain raycast agrees with sampled triangle interpolation.
	var error:=0.0
	for p in [Vector2(-12,0),Vector2(45,5),Vector2(100,-12),Vector2(177,14),Vector2(280,-3)]:
		var y:float=lab.arena.surface_height(p.x,p.y)
		var query:=PhysicsRayQueryParameters3D.create(Vector3(p.x,y+3,p.y),Vector3(p.x,y-3,p.y),1)
		var hit:Dictionary=lab.arena.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():error=999.0
		else:error=maxf(error,absf(hit.position.y-y))
	check(error<.015,"real physical terrain mesh agrees with exact height query")
	await ticks(150)
	check(lab.arena.targets.all(func(t):return not t.counted and not t.touched) and lab.score==0,"settling alone never scores")
	var first:=await natural(0.0,9.0)
	check(first.path_m>=125.0 and first.elapsed>=10.0 and first.sections.size()>=3,"default real release sustained through multiple connected yards")
	check(first.hits>=3 and first.peak_mps>=12 and first.score>0,"default real collision variety yields hits, score and speed")
	check(first.reason=="physical_rest","default full course comes to actual rest in the graded dockyard runout, not an artificial end")
	check(first.reason!="physical_rest" or first.rest_seconds>=lab.REST_SECONDS,"genuine continuous physical rest duration")
	var old_score:int=lab.score
	await ticks(150)
	check(lab.score==old_score,"finished run cannot accrue new score")
	lab.reset_trial()
	var alternate:=await natural(6.0,10.0)
	check(alternate.path_m>=65.0 and alternate.sections.size()>=2,"alternate player heading traverses broad connected terrain")
	var separation:=0.0
	for x in first.lateral:
		if alternate.lateral.has(x):separation=maxf(separation,absf(first.lateral[x]-alternate.lateral[x]))
	check(separation>4.0,"chosen headings create meaningfully different actual lateral routes, even if terrain naturally converges at runout")
	# Real second launch crossing the actual terrain edge, not artificial timer.
	lab.reset_trial();lab.launch();await ticks(2)
	lab.tire.global_position=Vector3(35,lab.arena.surface_height(35,37.9)+.5,37.9)
	lab.tire.linear_velocity=Vector3(0,0,9)
	for i in 60:
		await physics_frame
		if not lab.active:break
	check(lab.run_reason=="out_of_bounds" and not lab.active and lab.outcome=="OUT OF COURSE","actual physical map-boundary crossing is failure, not success")
	# Real provided selector reaches preserved introductory practice.
	lab._set_course(1);await ticks(10)
	check(not lab.full_course and lab.arena.targets.size()==27 and lab.score==0,"compact 27-target beginner experiment remains accessible")
	lab.sliders["Aim (degrees)"].value=0
	lab.sliders["Launch speed (m/s)"].value=9
	lab.launch();await ticks(450)
	check(lab.knocked>0 and lab.score==lab.knocked*100,"compact original physics target scoring preserved")
	lab._set_course(0);await ticks(8)
	check(lab.full_course and lab.arena.targets.size()>=60 and lab.outcome=="READY","returns to extended course with clean trial")
	print("INDUSTRIAL COURSE QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
func IndustryLabels(arena:LabArena)->Array:
	var seen:Dictionary={}
	for t in arena.targets:seen[t.target_kind]=true
	return seen.keys()
