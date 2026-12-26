extends SceneTree
# Actual user control widget launches only; no direct score/contact calls.
var checks:=0
var bad:=0
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func roll(g:Node,deliberate:bool,power:float=0.,loft:float=0.)->void:
	var h:Control=g.timing_hud
	if deliberate:
		var angle:=0.
		if g is AdvancedTireTrials and g.mode==AdvancedTireTrials.Mode.GOLF:
			angle=rad_to_deg(atan2(g.goal.z-g.lie.z,g.goal.x-g.lie.x))
		h.aim_dial.selected.emit((angle-g.angle_slider.min_value)/(g.angle_slider.max_value-g.angle_slider.min_value))
		if g is AdvancedTireTrials and g.mode==AdvancedTireTrials.Mode.ARTIST:
			var start_z:float=g.chain_bodies[0].position.z
			for i in roundi(absf(start_z)/.05):
				if start_z>0:h.offset_plus.pressed.emit()
				else:h.offset_minus.pressed.emit()
		h.power_meter.selected.emit((power-g.power_slider.min_value)/(g.power_slider.max_value-g.power_slider.min_value))
		if "loft_input" in g and is_instance_valid(g.loft_input):g.loft_input.value=loft
	h.set_button.pressed.emit()
	for i in 3000:
		await physics_frame
		if g.state==2:break # RESULT in both enum families
func run()->void:
	for entry in [["tire_bowling",12.,0.],["tire_curling",7.25,0.],["ring_toss",10.75,55.],["tire_golf",9.,0.],["avalanche_artist",9.,0.]]:
		var g:Node=load("res://scenes/"+entry[0]+".tscn").instantiate()
		root.add_child(g);await ticks(3)
		check(is_instance_valid(g.timing_hud) and g.power==g.power_slider.min_value and g.aim==0. and g.offset==0. and not g.power_slider.is_visible_in_tree() and not g.angle_slider.is_visible_in_tree(),"actual "+entry[0]+" minimum neutral user-ready input and hidden backing controls")
		# Explicit set-power button at neutral/minimum; no simulated aim assist.
		await roll(g,false)
		var weak:Dictionary=g.last_result.duplicate()
		var no_win:=false
		match str(entry[0]):
			"tire_bowling":no_win=not weak.get("strike",false)
			"tire_curling":no_win=int(weak.get("points",0))==0
			"ring_toss":no_win=not weak.get("landed",false)
			"tire_golf":no_win=not weak.get("reached",false)
			"avalanche_artist":no_win=int(weak.get("objects",0))<8 or int(weak.get("chain_depth",0))<4
		check(g.state==2 and no_win,"actual minimum neutral shot does not complete intended challenge "+entry[0])
		# Actual restart action, resets all aim/power to minimum once more.
		g._reset();await ticks(3)
		check(g.power==g.power_slider.min_value and g.aim==0. and g.offset==0.,"restart resets user shot controls")
		await roll(g,true,float(entry[1]),float(entry[2]))
		var good:Dictionary=g.last_result.duplicate();var success:=false
		match str(entry[0]):
			"tire_bowling":success=good.get("strike",false) and int(good.get("pins",0))==10
			"tire_curling":success=int(good.get("points",0))==100
			"ring_toss":success=good.get("landed",false) and int(good.get("points",0))==100
			"tire_golf":success=good.get("reached",false) and int(g.hole_strokes)==1
			"avalanche_artist":success=int(good.get("objects",0))>=8 and int(good.get("chain_depth",0))>=4
		check(g.state==2 and success,"deliberately chosen actual power/aim/loft hits intended target "+entry[0])
		print("MANUAL DEFAULTS ",entry[0]," weak=",JSON.stringify(weak)," deliberate=",JSON.stringify(good))
		root.remove_child(g);g.queue_free();await process_frame
	print("MANUAL DEFAULTS QA ",checks-bad,"/",checks)
	quit(bad)
