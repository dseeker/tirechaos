extends SceneTree
## Read-only actual published-source legal launch audit. Does not write records;
## later Golf fixtures choose existing stage solely to test opening shot.
var g:Node
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func load_mode(path:String)->void:
	if is_instance_valid(g):root.remove_child(g);g.queue_free();await process_frame
	g=load("res://scenes/"+path+".tscn").instantiate();root.add_child(g);await ticks(4)
	if not g.choice.recordless():push_error("baseline audit must be recordless");quit(2)
func press_space()->void:
	root.gui_release_focus();var e:=InputEventKey.new();e.keycode=KEY_SPACE;e.pressed=true;g._unhandled_key_input(e)
func simple_shot(label:String,power:float,aim:=0.0,offset:=0.0)->void:
	g.power_slider.value=power;g.angle_slider.value=aim;g.offset_slider.value=offset;press_space()
	if g.state!=TireTrials.State.ROLLING:push_error("simple real launch failed");quit(2);return
	for i in 4200:
		await physics_frame
		if g.state==TireTrials.State.RESULT:break
	if g.state!=TireTrials.State.RESULT:push_error("simple natural terminal failed");quit(3);return
	var r:Dictionary=g.last_result.duplicate(true);print("MINI_BASELINE ",JSON.stringify({"mode":"bowling" if g.mode==TireTrials.Mode.BOWLING else "curling","label":label,"stage":g.round_index+1,"shot":g.shot,"power":power,"aim":aim,"offset":offset,"result":r}));g.advance();await ticks(4)
func adv_shot(label:String,power:float,aim:=0.0,offset:=0.0,loft:=45.0)->Dictionary:
	g.power_slider.value=power;g.angle_slider.value=aim;g.offset_slider.value=offset;g.extra_slider.value=loft
	press_space()
	if g.state!=AdvancedTireTrials.State.RUNNING:push_error("advanced real launch failed");quit(2);return {}
	for i in 4200:
		await physics_frame
		if g.state==AdvancedTireTrials.State.RESULT:break
	if g.state!=AdvancedTireTrials.State.RESULT:push_error("advanced natural terminal failed");quit(3);return {}
	var r:Dictionary=g.last_result.duplicate(true);print("MINI_BASELINE ",JSON.stringify({"mode":g.mode,"label":label,"stage":g.stage+1,"power":power,"aim":aim,"offset":offset,"loft":loft,"result":r}));return r
func run()->void:
	await load_mode("tire_bowling")
	while g.state!=TireTrials.State.COMPLETE:await simple_shot("untouched_minimum",3.0)
	print("BASELINE_COMPLETE BOWLING minimum physical score=",g.bowling_score)
	await load_mode("tire_bowling")
	while g.state!=TireTrials.State.COMPLETE:await simple_shot("neutral_12",12.0)
	print("BASELINE_COMPLETE BOWLING neutral physical score=",g.bowling_score)
	for power in [3.0,7.25]:
		await load_mode("tire_curling")
		while g.state!=TireTrials.State.COMPLETE:await simple_shot("untouched_minimum" if power==3 else "neutral_calibrated",power)
		print("BASELINE_COMPLETE CURLING power=",power," side scores=",g.curling_score," shots=",g.shot)
	for kind in ["untouched_minimum","neutral_calibrated"]:
		await load_mode("ring_toss")
		for stage in 8:
			var p:=2.0 if kind=="untouched_minimum" else 10.75*sqrt((g.pole_base.x-g.lie.x)/9.5)+(.25 if stage in [2,3,4,6,7] else 0.0)
			await adv_shot(kind,p,0,0,20 if kind=="untouched_minimum" else 55)
			g.advance();await ticks(4)
		print("BASELINE_COMPLETE RING ",kind," score=",g.score," state=",g.state)
	await load_mode("tire_golf")
	for stage in 18:
		for kind in ["untouched_minimum","neutral_range_power"]:
			g.stage=stage;g._build_stage();await ticks(4)
			var range_m:=Vector2(g.goal.x-g.lie.x,g.goal.z-g.lie.z).length()
			await adv_shot(kind,2.0 if kind=="untouched_minimum" else clampf(sqrt(range_m*2.7),3.0,13.75),0,0)
	for kind in ["untouched_minimum","neutral_9","intentional_starter"]:
		await load_mode("avalanche_artist")
		for stage in 5:
			await adv_shot(kind,2.0 if kind=="untouched_minimum" else 9.0,0.0,g.chain_bodies[0].position.z if kind=="intentional_starter" else 0.0)
			g.advance();await ticks(4)
		print("BASELINE_COMPLETE ARTIST ",kind," score=",g.score," state=",g.state," stage=",g.stage)
	# Explicit existing late-stage fixture to seek actual partial, legal chain.
	await load_mode("avalanche_artist")
	for stage in [2,3,4]:
		for heading in [10.0,12.0,15.0,18.0]:
			g.stage=stage;g._build_stage();await ticks(4);var side:=signf(g.chain_bodies[0].position.z)
			await adv_shot("late_tail_partial",9.0,side*heading,-side*1.6)
	print("MINI_CHALLENGE_BASELINE_DONE");quit()
