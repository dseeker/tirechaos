extends SceneTree
# Real launches on both mini-games, with no direct calls to score or contact.
var game: TireTrials
var failures:=0
var checks:=0
func _initialize() -> void: call_deferred("_run")
func check(condition:bool,message:String) -> void:
	checks+=1
	print(("PASS " if condition else "FAIL ")+message)
	if not condition: failures+=1
func ticks(n:int) -> void:
	for i in n: await physics_frame
func launch_and_wait(power:float,aim:float,offset:float,m:int=4200) -> void:
	game.power_slider.value=power
	game.angle_slider.value=aim
	game.offset_slider.value=offset
	check(game.launch(),"real launch accepted")
	await ticks(1)
	print("LAUNCH ",game.mode," power ",power," aim ",aim," offset ",offset)
	for i in m:
		await physics_frame
		if game.state==TireTrials.State.RESULT: break
	check(game.state==TireTrials.State.RESULT,"run settled within physics time budget")
	print("RESULT ",game.last_result)

func load_mode(path:String) -> void:
	if is_instance_valid(game):
		root.remove_child(game)
		game.queue_free()
	game=load(path).instantiate()
	root.add_child(game)
	await ticks(3)
func _run() -> void:
	await load_mode("res://scenes/tire_bowling.tscn")
	check(game.pins.size()==10,"10 physical pins in opening rack")
	check(game.state==TireTrials.State.AIM,"bowling ready state")
	await launch_and_wait(12.0,0.0,0.0)
	check(game.last_result.pins==10 and game.last_result.strike,"straight actual launch produces a ten-pin strike")
	check(game.bowling_score==game.last_result.pins*10+(200 if game.last_result.strike else 0),"first roll score is derived from count and strike")
	var first:=game.bowling_score
	var first_down:=game.down_this_round
	game.advance()
	await ticks(4)
	if first_down<10:
		check(game.roll_index==1 and game.pins.size()==10-first_down,"second throw preserves standing pins")
		await launch_and_wait(12,2,-0.2)
		check(game.bowling_score==first+game.last_result.pins*10+(100 if game.last_result.spare else 0),"spare or regular points added exactly once")
		check(game.down_this_round<=10,"no repeated pin scores")
		game.advance()
		await ticks(4)
	check(game.round_index==1,"progresses to moving rack")
	var old:=game.pins[0].position
	await ticks(75)
	check(old.distance_to(game.pins[0].position)>0.03,"moving pins change actual positions before launch")
	# Play through three racks from input. Natural score can vary with aiming.
	var real_spare:=false
	while game.state!=TireTrials.State.COMPLETE:
		var second_offset:=0.0
		var second_aim:=0.0
		if game.roll_index==1 and game.pins.size()==1:
			var last_pin:=game.pins[0]
			second_offset=clampf(last_pin.position.z,-2.1,2.1)
			second_aim=rad_to_deg(atan2(last_pin.position.z-second_offset,last_pin.position.x-TireTrials.START_X))
		await launch_and_wait(12,second_aim,second_offset)
		if game.last_result.spare:
			real_spare=true
			check(game.last_result.points==game.last_result.pins*10+100,"real spare bonus is awarded exactly once")
		game.advance()
		await ticks(4)
	check(real_spare,"second real launch at remaining pin demonstrates a spare")
	check(game.round_index==TireTrials.ROUND_LIMIT,"bowling three-rack match finishes")
	check(game.bowling_score>=first,"final bowling score conserved")
	await load_mode("res://scenes/tire_curling.tscn")
	check(game.state==TireTrials.State.AIM,"curling ready state")
	check(TireTrials.curling_ring_score(0.0)==100 and TireTrials.curling_ring_score(.9)==50 and TireTrials.curling_ring_score(1.3)==20 and TireTrials.curling_ring_score(2.0)==10 and TireTrials.curling_ring_score(2.5)==0,"scoring ring edges match visual geometry")
	# Test actual slider powers. An 8 m/s stone can slip on the low-friction
	# ice for tens of meters. Tune from measured physical results if necessary.
	await launch_and_wait(6.5,0.0,0.0)
	var a:RigidBody3D=game.active_tire
	var first_end:=a.position
	check(a.position.x>TireTrials.START_X+5,"stone slides naturally across low-friction ice")
	check(a.visible,"opening stone remains in bounds")
	check(game.curling_score[0]==TireTrials.curling_ring_score(Vector2(a.position.x-TireTrials.TARGET_X,a.position.z).length()),"A scores from its physical position")
	game.advance()
	await ticks(3)
	check(game.player==1 and game.stones.size()==1,"hot-seat player B inherits live opposing stone")
	await launch_and_wait(8.0,0.0,0.0)
	check(game.stones.size()==2,"two physical stones remain available for blocking")
	check(a.position.distance_to(first_end)>0.25,"second physical stone displaced the first")
	check(game.curling_score==game._calculate_curling_scores(),"curling scores recalculate after displacement")
	while game.state!=TireTrials.State.COMPLETE:
		game.advance()
		await ticks(2)
		if game.state==TireTrials.State.AIM: await launch_and_wait(7.0,1.0 if game.player==0 else -1.0,0.15 if game.player==0 else -0.15)
	check(game.shot==TireTrials.STONES_PER_SIDE*2,"six-shot hot-seat game completes")
	check(game.curling_score==game._calculate_curling_scores(),"final score still matches actual ring positions")
	game.advance()
	await ticks(5)
	await launch_and_wait(7.25,0,0)
	check(game.last_result.points==100,"precision physical 7.25 m/s release reaches central 100-point ring")
	print("TIRE TRIALS QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
