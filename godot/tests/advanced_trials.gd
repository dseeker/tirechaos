extends SceneTree
var game:AdvancedTireTrials
var checks:=0
var failures:=0
func _initialize():call_deferred("_run")
func check(ok:bool,label:String):
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:failures+=1
func ticks(n:int):
	for i in n:await physics_frame
func load_mode(path:String):
	if is_instance_valid(game):
		root.remove_child(game);game.queue_free()
	game=load("res://scenes/"+path+".tscn").instantiate()
	root.add_child(game);await ticks(4)
func fire(p:float,h:float=0.0,loft:float=45.0,off:float=0.0):
	game.power_slider.value=p;game.angle_slider.value=h;game.extra_slider.value=loft;game.offset_slider.value=off
	check(game.launch(),"real launch accepted")
	await ticks(1)
	for i in ceili(game.course_limit*120)+1200:
		await physics_frame
		if game.state!=AdvancedTireTrials.State.RUNNING:break
	check(game.state==AdvancedTireTrials.State.RESULT,"real run terminates")
	check(game.tire.position.is_finite() and game.tire.linear_velocity.is_finite(),"finite Jolt state")
	print("RESULT ",game.mode," ",game.stage," ",game.last_result," tire ",game.tire.position)
func golf_course()->void:
	await load_mode("tire_golf")
	check(game.state==AdvancedTireTrials.State.AIM and game.goal_radius>0,"Golf ready with physical green")
	await fire(9.0,rad_to_deg(atan2(game.goal.z-game.lie.z,game.goal.x-game.lie.x)))
	check(game.last_result.reached and game.hole_strokes==1 and game.score==125,"natural one-shot green earns under-par bonus")
	game.advance();await ticks(3)
	var before_lie:=game.lie
	await fire(14,35)
	check(not game.last_result.reached and game.hole_strokes==2 and game.lie.is_equal_approx(before_lie),"off-course physical launch costs penalty stroke and restores lie")
	game.advance();await ticks(3)
	var completed:=1
	var max_tries:=0
	while game.state!=AdvancedTireTrials.State.COMPLETE and max_tries<100:
		max_tries+=1
		var d:=game.goal-game.lie
		var range_m:=Vector2(d.x,d.z).length()
		var p:=clampf(sqrt(range_m*2.7),3.0,13.75)
		var heading:=rad_to_deg(atan2(d.z,d.x))
		game.angle_slider.value=heading
		check(absf(angle_difference(deg_to_rad(game.aim),deg_to_rad(heading)))<=deg_to_rad(.26),"actual golf control accepts physical lie-to-green bearing")
		await fire(p,heading)
		if game.last_result.reached: completed+=1
		game.advance();await ticks(3)
	check(completed==18 and game.state==AdvancedTireTrials.State.COMPLETE,"all 18 real golf holes complete")
	check(game.total_strokes>=18 and game.total_par>=36,"stroke/par totals conserved")
	var golf_records:=ConfigFile.new()
	check(not game.choice.recordless() and golf_records.load(AdvancedTireTrials.RECORD_PATH)==OK and int(golf_records.get_value(game._record_section(),"best_strokes",0))==game.total_strokes,"actual normal completed golf course best strokes persist")
func _run():
	if "--golf-only-qa" in OS.get_cmdline_user_args():
		await golf_course()
		print("ADVANCED GOLF ONLY QA %d assertions, %d failures"%[checks,failures]);quit(1 if failures>0 else 0);return
	await load_mode("dizzy_derby")
	check(game.state==AdvancedTireTrials.State.AIM,"Derby launch ready")
	game.power_slider.value=9
	check(game.launch(),"Derby starts with live articulated mannequin")
	await ticks(8)
	check(game.passenger.size()==7 and game.joints.size()==7,"seven independent bodies and real pin-joint harness")
	var arm:RigidBody3D=game.passenger[2]
	var before:Vector3=arm.position-game.passenger[0].position
	await ticks(75)
	check((arm.position-game.passenger[0].position).distance_to(before)>0.015,"dummy limb physically articulates relative to torso")
	for i in ceili(game.course_limit*120)+1200:
		await physics_frame
		if game.state==AdvancedTireTrials.State.RESULT:break
	check(game.state==AdvancedTireTrials.State.RESULT and game.last_result.spins>=3,"axle rotation produces real spin score")
	check(game.last_result.distance_m>=150 and game.last_result.duration_s>=25,"Derby natural long-course traversal measured")
	check(game.last_result.points==game.last_result.spins*100+(100 if game.last_result.success and not game.last_result.safety_stop else 0),"Derby score matches measured rotations")
	check(game.passenger.all(func(b):return b.position.is_finite() and b.position.distance_to(game.tire.position)<3.0),"dummy remains finite and harnessed")
	print("DERBY RESULT ",game.last_result)
	for i in 2:
		game.advance();await ticks(4);await fire(14.0 if i==1 else 9.0)
	check(game.last_result.safety_stop and not game.last_result.success and game.last_result.dizzy>=75.0,"high-power actual Derby triggers safety stop before simulated injury")
	game.advance()
	check(game.state==AdvancedTireTrials.State.COMPLETE,"three Derby runs finish")
	await load_mode("ring_toss")
	check(game.pole is AnimatableBody3D and game.pole_target_radius>0,"physical ring pole available")
	await fire(10.75,0,55)
	check(game.last_result.landed and game.last_result.distance<0.20,"actual airborne hollow ring encircles pole")
	check(game.last_result.combo==1 and game.last_result.points==100,"first successful ring scored")
	var old_radius:=game.pole_target_radius
	game.advance();await ticks(5)
	var old_pole:=game.pole.position
	await ticks(40)
	print("MOVING POLE ",old_pole," -> ",game.pole.position," base ",game.pole_base)
	check((game.pole.position.distance_to(old_pole)>0.005 or game.pole.position.distance_to(game.pole_base)>0.10) and game.pole_target_radius<old_radius,"next ring target moves and acceptance shrinks")
	# Aim at predicted moving pole position at ballistic landing (~1.82s).
	var pred:=sin((game.clock+1.82)*(0.65+0.15*game.stage))*minf(1.6,0.30+float(game.stage)*0.32)
	await fire(11.0,rad_to_deg(atan2(pred,game.pole_base.x-game.lie.x)),55)
	check(game.last_result.landed and game.last_result.combo==2 and game.last_result.points==200,"moving pole consecutive natural ring earns 2x combo")
	for i in AdvancedTireTrials.STAGES[AdvancedTireTrials.Mode.RING]-2:
		game.advance();await ticks(4);await fire(9.0,25,45)
		check(not game.last_result.landed,"deliberate off-angle toss misses instead of fake capture")
	game.advance()
	check(game.state==AdvancedTireTrials.State.COMPLETE,"eight progressive ring attempts finish")
	await golf_course()
	await load_mode("avalanche_artist")
	await fire(9.0,0.,45.,game.chain_bodies[0].position.z)
	check(game.last_result.objects>=8 and game.last_result.chain_depth>=4,"real domino cascade grows beyond tire contact")
	check(game.last_result.direct<game.last_result.objects,"indirect chain reactions count separately")
	check(game.shot==1,"one launch drives chain")
	for i in AdvancedTireTrials.STAGES[AdvancedTireTrials.Mode.ARTIST]-1:
		game.advance();await ticks(3);await fire(9.0,0.,45.,game.chain_bodies[0].position.z)
		check(game.last_result.chain_depth>=4,"advanced actual cascade chain")
	game.advance()
	check(game.state==AdvancedTireTrials.State.COMPLETE,"five Artist levels complete")
	await load_mode("speed_demon")
	await fire(9.0,30)
	check(not game.last_result.finished,"off-line physical speed trial fails")
	game.advance();await ticks(4)
	check(game.stage==0 and game.state==AdvancedTireTrials.State.AIM,"failed course offers genuine retry")
	for i in 3:
		var cleared:=false
		for p in [9.0,10.0,12.0,13.0] if i==0 else [10.0,12.0,13.0,9.0]:
			await fire(p)
			if game.last_result.finished and game.last_result.checkpoints==game.last_result.required:
				check(game.last_result.distance_m>=[1200.0,1950.0,2800.0][i] and game.last_result.duration_s>=20.0,"long physical route measured across escalating stage")
				cleared=true
				game.advance();await ticks(3)
				break
			game.advance();await ticks(3)
		check(cleared,"all ordered physical checkpoint gates cleared")
	check(game.state==AdvancedTireTrials.State.COMPLETE and game.speed_total_time>0,"three timed descents finish")
	var cfg:=ConfigFile.new()
	check(cfg.load(AdvancedTireTrials.RECORD_PATH)==OK and cfg.get_value("SPEED DEMON / EXPEDITION","time_1",0.0)>0,"local measured course best persists")
	print("ADVANCED TRIALS QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
