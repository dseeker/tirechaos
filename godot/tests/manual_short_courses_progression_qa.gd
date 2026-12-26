extends SceneTree
# Genuine ordinary progression, explicit player-like set power and direction.
# No position/score injection; one scene at a time, no long mountain meshes.
var ok:=0
var bad:=0
func check(c:bool,m:String)->void:
	ok+=int(c);bad+=int(not c);print(("PASS " if c else "FAIL ")+m)
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func launch_and_wait(g:AdvancedTireTrials,p:float,aim:float,offset:float)->void:
	g.power_slider.value=p;g.angle_slider.value=aim;g.offset_slider.value=offset
	g.timing_hud.set_button.pressed.emit()
	for i in 3000:
		await physics_frame
		if g.state==AdvancedTireTrials.State.RESULT:break
func run()->void:
	var g:AdvancedTireTrials=load("res://scenes/tire_golf.tscn").instantiate()
	root.add_child(g);await ticks(3)
	var successes:=0;var tries:=0;var avoid_bunker:=false
	while g.state!=AdvancedTireTrials.State.COMPLETE and tries<100:
		# After a bunker penalty use an explicit short safe lay-up toward
		# the fairway centre before returning to the visible green.
		var aim_point:=g.goal
		if avoid_bunker:aim_point=Vector3(minf(g.goal.x-3.,g.lie.x+4.),g.lie.y,0.)
		var d:=aim_point-g.lie;var dist:=Vector2(d.x,d.z).length()
		var p:=clampf(sqrt(dist*2.7),3.,13.75)
		var heading:=rad_to_deg(atan2(d.z,d.x))
		await launch_and_wait(g,p,heading,0.)
		tries+=1
		if g.state!=AdvancedTireTrials.State.RESULT:
			check(false,"Golf shot terminal state");break
		if g.last_result.reached:
			successes+=1;print("GOLF ACTUAL HOLE ",g.stage+1," strokes=",g.hole_strokes," goal=",g.goal," angle=",heading," power=",p)
		else:print("GOLF ACTUAL MISS ",g.stage+1," ",g.last_result.reason," next lie=",g.lie," goal=",g.goal)
		avoid_bunker=not g.last_result.reached and str(g.last_result.reason).contains("SAND TRAP")
		g.advance();await ticks(3)
	check(successes==18 and g.state==AdvancedTireTrials.State.COMPLETE,"all 18 revised physical Golf greens actually reached under explicit aim and power")
	print("GOLF PROGRESSION shots=",tries," reached=",successes," strokes=",g.total_strokes)
	root.remove_child(g);g.queue_free();await process_frame
	g=load("res://scenes/avalanche_artist.tscn").instantiate()
	root.add_child(g);await ticks(3)
	for i in 5:
		var offset:=g.chain_bodies[0].position.z
		await launch_and_wait(g,9.,0.,offset)
		check(g.state==AdvancedTireTrials.State.RESULT and int(g.last_result.chain_depth)>=4 and int(g.last_result.objects)>0,"Artist stage %d actual offset/charge domino cascade"%[i+1])
		print("ARTIST ACTUAL STAGE ",i+1," offset=",offset," result=",JSON.stringify(g.last_result))
		g.advance();await ticks(3)
	check(g.state==AdvancedTireTrials.State.COMPLETE,"five revised Artist stages finish")
	root.remove_child(g);g.queue_free();await process_frame
	print("MANUAL SHORT COURSES QA ",ok,"/",ok+bad)
	quit(bad)
