extends SceneTree
# Actual mode input path only, shared golf widget signals drive existing
# backing UI and real physical launches, no fake score or contact.
var checks:=0
var bad:=0
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var bowling:TireTrials=load("res://scenes/tire_bowling.tscn").instantiate();root.add_child(bowling);await ticks(3)
	var hud:Control=bowling.timing_hud
	check(is_instance_valid(hud) and hud.visible and not bowling.power_slider.get_parent().visible and bowling.power_slider.focus_mode==Control.FOCUS_NONE,"actual Bowling uses golf-style control, old backing sliders hidden")
	if not is_instance_valid(hud):quit(1);return
	check(bowling.power==bowling.power_slider.min_value and bowling.aim==0 and bowling.offset==0 and hud.power_value==bowling.power,"actual initial meter and physics input minimum / neutral")
	check(bowling.choose_tire("child_bike"),"DEV child class selected in actual mode")
	var dial:Control=hud.aim_dial;dial.selected.emit(.75)
	hud.offset_plus.pressed.emit();hud.power_meter.selected.emit(.55)
	check(bowling.aim>0 and bowling.offset>0 and bowling.power>bowling.power_slider.min_value and hud.power_value==bowling.power,"actual dial and clicked meter emit real launch inputs")
	hud.charge_button.button_down.emit()
	# Controlled elapsed-process call exercises the real gauge timer;
	# crossing peak / return never fires until explicit release action.
	hud._process(2.40)
	check(bowling.state==TireTrials.State.AIM and hud.charging and bowling.active_tire==null,"holding charge through peak does not auto-launch")
	hud.charge_button.button_up.emit()
	await ticks(8)
	check(bowling.state==TireTrials.State.ROLLING and is_instance_valid(bowling.active_tire) and absf(bowling.active_tire.mass-.36)<.001 and bowling.active_tire.linear_velocity.length()>0.,"actual explicit release drives selected child tire and real physics")
	check(not hud.visible and not bowling.shot_button.visible and bowling.shot_button.disabled and bowling.choice.picker.disabled and not bowling.power_slider.editable,"actual live shot hides dormant Next and disables tire/power changes")
	for i in 2000:
		await physics_frame
		if bowling.state==TireTrials.State.RESULT:break
	check(bowling.state==TireTrials.State.RESULT and bowling.calm_clock>.6 and bowling.shot_clock<=16.0 and bowling.last_result.has("pins"),"actual physical shot settles naturally without a test-injected result")
	check(not hud.visible and bowling.shot_button.visible and not bowling.shot_button.disabled and bowling.shot_button.text.begins_with("NEXT") and bowling.choice.picker.disabled and not bowling.power_slider.editable,"actual settled shot enables Next without tire/power changes")
	bowling.shot_button.pressed.emit();await ticks(2)
	check(bowling.state==TireTrials.State.AIM and hud.visible and not bowling.choice.picker.disabled and bowling.power==bowling.power_slider.min_value and bowling.aim==0. and bowling.offset==0.,"actual Next returns to fresh neutral aim and unlocked controls")
	root.remove_child(bowling);bowling.queue_free();await process_frame
	var ring:AdvancedTireTrials=load("res://scenes/ring_toss.tscn").instantiate();root.add_child(ring);await ticks(3)
	hud=ring.timing_hud
	check(is_instance_valid(hud) and is_instance_valid(ring.loft_input) and ring.pitch==ring.extra_slider.min_value and not ring.extra_slider.get_parent().visible,"actual Ring Toss has numeric loft and hidden backing slider, starts minimum")
	if not is_instance_valid(hud):quit(1);return
	check(ring.choose_tire("child_bike"),"compatible actual early-stage ring selected")
	ring.loft_input.value=35.;hud.aim_dial.selected.emit(.55);hud.power_meter.selected.emit(.60)
	check(ring.pitch==35. and ring.aim>0 and ring.power>ring.power_slider.min_value and ring.state==AdvancedTireTrials.State.AIM,"actual Ring input intentionally sets loft, aim and power before launch")
	hud.set_button.pressed.emit();await ticks(8)
	check(ring.state==AdvancedTireTrials.State.RUNNING and is_instance_valid(ring.tire) and absf(ring.tire.mass-.36)<.001 and ring.tire.linear_velocity.length()>0.,"actual accessible set-power launch drives real open ring body")
	root.remove_child(ring);ring.queue_free();await process_frame
	print("MODE TIMING INTEGRATION ",checks-bad,"/",checks)
	quit(bad)
