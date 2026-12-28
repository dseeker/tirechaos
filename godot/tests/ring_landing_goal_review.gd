extends SceneTree
## Real visible moving-pole phase, ordinary controls, natural rigid solver.
var g:AdvancedTireTrials
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func open(path:String)->void:
	if is_instance_valid(g):root.remove_child(g);g.queue_free();await process_frame
	g=load("res://scenes/"+path+".tscn").instantiate();root.add_child(g);await ticks(4)
func shot(label:String)->Dictionary:
	var before:=g.shot;var combo:=g.combo;var score:=g.score;var stage:=g.stage;var release_clock:=g.clock
	var required:=g.pole_target_radius
	var h:=g.timing_hud as GolfTimingHUD
	var power:=g.power;var aim:=g.aim;var pitch:=g.pitch
	h.set_button.pressed.emit()
	check(g.state==AdvancedTireTrials.State.RUNNING and g.shot==before+1 and is_equal_approx(g.tire.linear_velocity.length(),power),label+" real explicit launch")
	for i in 2000:
		await physics_frame
		if g.state==AdvancedTireTrials.State.RESULT:break
	check(g.state==AdvancedTireTrials.State.RESULT and g.tire.position.is_finite(),label+" finite natural terminal")
	var r:=g.last_result.duplicate(true)
	check(r.duration_s>0.0 and r.duration_s<12.1,label+" original finite duration")
	check(r.points==(100*(combo+1) if r.landed else 0) and r.combo==(combo+1 if r.landed else 0) and r.score==score+r.points,label+" original points and combo reset preserved")
	if r.landed:check(r.distance<=required and r.flatness>.88 and g.ring_hold>.28,label+" actual centered flat dwell solver, not a synthetic goal")
	check(g.launch_button.text==("CONTINUE ▶" if r.landed else "RETRY TOSS"),label+" real result action")
	print("RING_GOAL_ACTUAL ",JSON.stringify({"stage":stage+1,"label":label,"input":[power,aim,pitch],"release_clock":release_clock,"actual_ring_hold":g.ring_hold,"button":g.launch_button.text,"result":r}))
	g.advance();await ticks(4)
	check(g.stage==stage+int(r.landed) and g.score==score+r.points,label+" actual advance or retry preserves score")
	return r
func aim_timed(stage:int,variant:Vector3)->void:
	var radius:=minf(1.6,.30+float(stage)*.32) if stage>0 else 0.
	var frequency:=.65+.15*stage
	if stage>0:
		var alignment:=fposmod(PI*.5-(g.clock+2.0+variant.z)*frequency,TAU)/frequency
		await ticks(ceili(alignment*120.0))
	var x:=g.pole_base.x-g.lie.x
	var r:=Vector2(x,radius).length()
	g.power_slider.value=10.75*sqrt(r/9.5)+(.25 if stage in [2,3,4,6,7] else 0.)+variant.x
	g.angle_slider.value=rad_to_deg(atan2(radius,x));g.loft_input.value=55.+variant.y
func run()->void:
	check(RingLandingGoal.requested(PackedStringArray([RingLandingGoal.FLAG])) and not RingLandingGoal.requested(PackedStringArray([RingLandingGoal.FLAG,RingLandingGoal.NEGATIVE])) and not RingLandingGoal.requested(PackedStringArray()),"default off and negative wins")
	check(RingLandingGoal.requested(PackedStringArray(),true,false) and not RingLandingGoal.requested(PackedStringArray([RingLandingGoal.FLAG]),true,true),"web flag source precedence")
	var path:=AdvancedTireTrials.RECORD_PATH;var f:=FileAccess.open(path,FileAccess.WRITE);f.store_string("[sentinel]\nscore=123\n");f.close()
	await open("ring_toss")
	check(g.ring_goal_review and g.choice.recordless(),"review recordless after ordinary entitlement")
	for stage in 8:
		check(g.stage==stage and g.state==AdvancedTireTrials.State.AIM,"natural progression opens stage "+str(stage+1))
		check(g.power==2. and g.aim==0. and g.offset==0. and g.pitch==20. and g.record_label.text.contains("LAND TO ADVANCE"),"minimum settings and clear goal stage "+str(stage+1))
		var r:=await shot("untouched_minimum")
		check(not r.landed and r.points==0 and g.stage==stage,"true minimum miss cannot advance stage "+str(stage+1))
		var cleared:=false
		for variant in [Vector3.ZERO,Vector3(.25,0,0),Vector3(-.25,0,0),Vector3(.5,0,0),Vector3(0,-5,0),Vector3(0,5,0),Vector3(0,0,-.15),Vector3(0,0,.15),Vector3(.25,0,-.15),Vector3(-.25,0,.15)]:
			await aim_timed(stage,variant)
			var t:=await shot("deliberate_timed")
			if t.landed:cleared=true;break
		check(cleared,"genuine deliberate timed landing advances stage "+str(stage+1))
	check(g.state==AdvancedTireTrials.State.COMPLETE,"eight physically landed stages complete")
	check(FileAccess.get_file_as_string(path)=="[sentinel]\nscore=123\n","preexisting ordinary record unchanged")
	await open("tire_golf");check(not g.ring_goal_review and not g.record_label.text.contains("LAND TO ADVANCE"),"non-Ring mode unaffected")
	print("RING LANDING GOAL QA %d assertions, %d failures"%[checks,failures]);quit(1 if failures else 0)
