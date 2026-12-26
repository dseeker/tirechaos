extends SceneTree
# Explicit ordinary player settings; timing waits for visible moving pole.
var ok:=0
var bad:=0
func check(c:bool,m:String)->void:
	ok+=int(c);bad+=int(not c);print(("PASS " if c else "FAIL ")+m)
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var g:AdvancedTireTrials=load("res://scenes/ring_toss.tscn").instantiate()
	root.add_child(g);await ticks(4)
	var landed:=0
	for stage in 8:
		check(g.state==AdvancedTireTrials.State.AIM and g.stage==stage,"stage %d opens for normal input"%[stage+1])
		var radius:=minf(1.6,.30+float(stage)*.32) if stage>0 else 0.
		var frequency:=.65+.15*stage
		# Wait for the target to be near an extremum on touchdown, reducing
		# its lateral velocity. This is actual elapsed game time, not a phase edit.
		if stage>0:
			var alignment:=fposmod(PI*.5-(g.clock+2.0)*frequency,TAU)/frequency
			await ticks(ceili(alignment*120.0))
		var x:=g.pole_base.x-g.lie.x
		var r:=Vector2(x,radius).length()
		# Use an extra quarter m/s on the tighter calibrated later caps,
		# established by isolated real throw trials. Not a game default.
		var p:=10.75*sqrt(r/9.5)+(.25 if stage in [2,3,4,6,7] else 0.)
		var h:=rad_to_deg(atan2(radius,x))
		g.power_slider.value=p;g.angle_slider.value=h;g.loft_input.value=55.
		g.timing_hud.set_button.pressed.emit()
		for i in 2000:
			await physics_frame
			if g.state==AdvancedTireTrials.State.RESULT:break
		check(g.state==AdvancedTireTrials.State.RESULT and g.tire.position.is_finite(),"stage %d actual throw terminates with finite physics"%[stage+1])
		landed+=int(g.last_result.landed)
		print("RING ACTUAL STAGE ",stage+1," explicit power=",p," aim=",h," result=",JSON.stringify(g.last_result))
		g.advance();await ticks(4)
	check(g.state==AdvancedTireTrials.State.COMPLETE,"eight manual attempts finish normally")
	check(landed==8,"all eight poles physically landed under deliberate timed input")
	print("RING ACTUAL PROGRESSION landed=",landed,"/8")
	root.remove_child(g);g.queue_free();await process_frame
	print("MANUAL RING QA ",ok,"/",ok+bad);quit(bad)
