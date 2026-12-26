extends SceneTree
# Test actual viewport-dispatched pointer events, not direct signals.
func _initialize()->void:call_deferred("run")
func ticks(n:int)->void:
	for i in n:await process_frame
func click(p:Vector2)->void:
	var m:=InputEventMouseMotion.new();m.position=p;m.global_position=p;root.push_input(m,true);await ticks(2)
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=pressed;root.push_input(e,true);await ticks(2)
func run()->void:
	root.size=Vector2i(1280,720)
	var g:TireTrials=load("res://scenes/tire_bowling.tscn").instantiate();root.add_child(g);await ticks(10)
	var h:=g.timing_hud
	print("RECT viewport=",root.get_visible_rect()," aim=",h.aim_dial.get_global_rect()," charge=",h.charge_button.get_global_rect()," power=",h.power_meter.get_global_rect()," launch=",h.set_button.get_global_rect())
	h.set_button.pressed.connect(func():print("SET BUTTON PRESSED"));h.launch_requested.connect(func():print("LAUNCH SIGNAL"))
	var point:Vector2=h.power_meter.get_global_rect().get_center()+Vector2(h.power_meter.size.x*.25,0)
	await click(point)
	print("AFTER POWER ",g.power," hovered=",root.gui_get_hovered_control())
	await click(h.set_button.get_global_rect().get_center())
	print("AFTER CLICK ",g.state," hovered=",root.gui_get_hovered_control()," focus=",root.gui_get_focus_owner()," shot=",g.shot)
	var good:=g.state==TireTrials.State.ROLLING and g.shot==1
	print(("PASS " if good else "FAIL ")+"actual viewport pointer launch transitions exactly one shot")
	quit(0 if good else 1)
