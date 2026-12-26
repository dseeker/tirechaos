extends SceneTree
# Isolated late-stage availability fixtures: choose the existing stage,
# then only real timed player input and physics. No modified body/target.
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var g:AdvancedTireTrials=load("res://scenes/ring_toss.tscn").instantiate()
	root.add_child(g);await ticks(4)
	var clears:=0
	for stage in [2,3,4,6,7]:
		var success:=false;var attempts:=0
		for variant in [Vector3(0,0,0),Vector3(.25,0,0),Vector3(-.25,0,0),Vector3(.5,0,0),Vector3(0,-5,0),Vector3(0,5,0),Vector3(.25,0,-.15),Vector3(.25,0,.15),Vector3(-.25,0,-.15),Vector3(-.25,0,.15)]:
			g.stage=stage;g._build_stage();await ticks(4)
			var radius:=minf(1.6,.30+float(stage)*.32)
			var frequency:float=.65+.15*stage
			var phase:float=fposmod(PI*.5-(g.clock+2.0+variant.z)*frequency,TAU)/frequency
			await ticks(ceili(phase*120.0))
			var x:=g.pole_base.x-g.lie.x
			var r:=Vector2(x,radius).length()
			var p:float=10.75*sqrt(r/9.5)+variant.x
			var h:=rad_to_deg(atan2(radius,x))
			g.power_slider.value=p;g.angle_slider.value=h;g.loft_input.value=55.+variant.y
			var release_clock:=g.clock
			g.timing_hud.set_button.pressed.emit();attempts+=1
			for i in 2000:
				await physics_frame
				if g.state==AdvancedTireTrials.State.RESULT:break
			print("RING LATE ",stage+1," attempt=",attempts," actual settings=",g.power,",",g.aim,",",g.pitch,", clock=",release_clock," result=",JSON.stringify(g.last_result))
			if g.last_result.landed:
				success=true;break
		clears+=int(success);print("RING LATE STAGE ",stage+1," ","PASS" if success else "UNPROVEN"," after ",attempts," legitimate shots")
	print("RING LATE SOLVABILITY ",clears,"/5");quit(0 if clears==5 else 1)
