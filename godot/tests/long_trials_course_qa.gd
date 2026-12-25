extends SceneTree
# Real runs through every long downhill course. No body teleportation,
# checkpoint injection, scripted velocity or substituted records.
var game:AdvancedTireTrials
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func launch(power:float)->void:
	game.power_slider.value=power
	check(game.launch(),"real launch")
	for i in ceili(game.course_limit*120)+1200:
		await physics_frame
		if game.state!=AdvancedTireTrials.State.RUNNING:break
	check(game.state==AdvancedTireTrials.State.RESULT,"actual terminal state")
	print("LONG TRIAL RESULT ",game.mode," stage=",game.stage+1," ",game.last_result)
func run()->void:
	for mode in ["speed_demon","dizzy_derby"]:
		if is_instance_valid(game):
			root.remove_child(game);game.queue_free()
		game=load("res://scenes/"+mode+".tscn").instantiate()
		root.add_child(game)
		await ticks(3)
		var prev_speed:=0.0
		for i in 3:
			await launch(9.0)
			check(game.last_result.success,"nominal launch finishes course "+str(i+1))
			check(game.last_result.duration_s>=35.0,"meaningful measured duration")
			check(game.last_result.reached_section==game.course_sections.size(),"actual final named terrain sector reached")
			check(game.physical_course_tiles>=4 and game.physical_course_triangles>5000,"real indexed metre course geometry tiled")
			check(game.last_result.terminal_position[0]>=game.goal.x,"actual finish-plane crossing")
			if mode=="speed_demon":
				check(game.last_result.distance_m>=[1200.0,1950.0,2800.0][i],"actual long distance")
				check(game.last_result.checkpoints==game.last_result.required,"all swept physical gates")
				check(game.last_result.top_speed_kmh>prev_speed,"escalating measured velocity")
				prev_speed=game.last_result.top_speed_kmh
			else:
				check(game.last_result.distance_m>=[650.0,1050.0,1500.0][i],"actual course traversed")
				check(game.last_result.spins>=20 and not game.last_result.safety_stop,"sustained actual axle rotation")
				check(game.passenger.all(func(b):return b.position.is_finite() and b.position.distance_to(game.tire.position)<3.0),"dummy harness remains physical and finite")
			game.advance()
			await ticks(3)
		check(game.state==AdvancedTireTrials.State.COMPLETE,"all three courses complete")
		if mode=="dizzy_derby":
			game._reset()
			game.stage=2;game._build_stage()
			await ticks(3)
			await launch(14.0)
			check(game.last_result.safety_stop and not game.last_result.success,"actual over-speed safety stop preserved")
	print("LONG TRIALS QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures else 0)
