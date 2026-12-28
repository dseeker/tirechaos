extends SceneTree
var g:Node
var mode:String
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(mode+" "+label)
func body()->RigidBody3D:return g.active_tire if g is TireTrials else g.tire
func open(path:String,stage:=0)->void:
	mode=path
	if is_instance_valid(g):root.remove_child(g);g.queue_free();await process_frame
	g=load("res://scenes/"+path+".tscn").instantiate();root.add_child(g);await ticks(4)
	if stage>0:g.stage=stage;g._build_stage();await ticks(4)
	check(g.choice.recordless(),"recordless")
func ready(variant:String,stage:int)->void:
	var h:=g.timing_hud as GolfTimingHUD
	var s:=int(g.shot)
	check(g.state==0 and not is_instance_valid(body()) and h.launch_enabled and not h.charging,"waiting no tire")
	check(is_equal_approx(g.power,g.power_slider.min_value) and is_equal_approx(h.power_value,h.power_min) and is_equal_approx(h.power_value,g.power),"power min")
	check(is_zero_approx(g.aim) and is_zero_approx(g.offset) and is_zero_approx(h.angle_value) and is_zero_approx(h.offset_value) and is_equal_approx(h.aim_dial.fraction,.5) and is_zero_approx(h.power_meter.fraction),"neutral visual/solver")
	if mode=="ring_toss":check(is_equal_approx(g.pitch,20.) and is_equal_approx(g.loft_input.value,20.),"minimum loft")
	await ticks(120)
	check(g.state==0 and not is_instance_valid(body()) and g.shot==s and is_equal_approx(h.power_value,h.power_min),"one second no auto launch")
	print("TRIAL_READY_ACTUAL ",JSON.stringify({"mode":mode,"stage":stage+1,"variant":variant,"power":g.power,"min":h.power_min,"aim":g.aim,"offset":g.offset,"power_fraction":h.power_meter.fraction,"aim_fraction":h.aim_dial.fraction,"shot":g.shot,"loft":g.pitch if mode=="ring_toss" else null}))
func shot(variant:String,stage:int)->void:
	var h:=g.timing_hud as GolfTimingHUD
	var s:=int(g.shot)
	var hold:=0.0
	if variant=="charge":
		h.aim_dial.selected.emit(.6)
		check(absf(g.aim)>0.1 and is_equal_approx(g.aim,h.angle_value),"aim input sync")
		if h.offset_enabled:h.offset_plus.pressed.emit();check(g.offset>0 and is_equal_approx(g.offset,h.offset_value),"offset input sync")
		h.charge_button.button_down.emit()
		await ticks(210)
		hold=h.charge_elapsed
		check(h.charging and hold>1.6 and g.state==0 and not is_instance_valid(body()) and g.shot==s,"held beyond full no auto launch")
		check(h.power_value>h.power_min and is_equal_approx(h.power_value,g.power),"charged power sync")
	else:check(is_equal_approx(g.power,h.power_min),"untouched min")
	var requested:=float(g.power)
	var requested_aim:=float(g.aim)
	if variant=="charge":h.charge_button.button_up.emit()
	else:h.set_button.pressed.emit()
	check(g.state==1 and g.shot==s+1 and is_instance_valid(body()),"one explicit physical launch")
	if not is_instance_valid(body()):return
	var velocity:=body().linear_velocity
	check(is_equal_approx(velocity.length(),requested),"initial physical speed equals selected power")
	check(absf(rad_to_deg(atan2(velocity.z,velocity.x))-requested_aim)<.01,"initial actual heading equals selected angle")
	var limit:=4200
	if mode in ["speed_demon","dizzy_derby"]:limit=ceili(g.course_limit*120.)+1200
	for i in limit:
		await physics_frame
		if g.state==2:break
	check(g.state==2,"natural terminal")
	print("TRIAL_SHOT_ACTUAL ",JSON.stringify({"mode":mode,"stage":stage+1,"variant":variant,"hold_seconds":hold,"power":requested,"aim":requested_aim,"initial_speed":velocity.length(),"result":g.last_result}))
func run()->void:
	for path in ["tire_bowling","tire_curling","ring_toss","tire_golf","avalanche_artist","speed_demon","dizzy_derby"]:
		await open(path);await ready("minimum",0);await shot("minimum",0)
		await open(path);await ready("charge",0);await shot("charge",0)
		if path in ["speed_demon","dizzy_derby"]:
			for stage in [1,2]:await open(path,stage);await ready("minimum",stage);await shot("minimum",stage)
	print("INTENT_CHECKS ",checks," failures ",failures);quit(0 if failures==0 else 1)
