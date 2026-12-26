extends SceneTree

var failures := 0
var checks := 0
var lab: Node3D

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
	checks += 1
	print("PASS " if ok else "FAIL ",label)
	lab._event("ui_check",{"name":label,"passed":ok})

func mouse(view: Viewport, p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = p
	e.global_position = p
	e.pressed = down
	view.push_input(e,true)
	await process_frame

func key(view: Viewport, code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	e.pressed = false
	Input.parse_input_event(e)
	await process_frame

func choose(option: OptionButton, index: int) -> void:
	var p := option.get_global_rect().get_center()
	await mouse(root,p,true)
	await mouse(root,p,false)
	var popup := option.get_popup()
	check(popup.visible,"dropdown opens: "+str(option.get_item_text(index)))
	if popup.visible:
		popup.set_focused_item(index)
		await key(popup,KEY_ENTER)
	await process_frame
	check(option.selected==index,"dropdown commits item %d"%index)

func _run() -> void:
	lab = (load("res://scenes/tire_lab.tscn") as PackedScene).instantiate()
	lab.full_course=false # explicitly test the preserved compact physics lesson
	root.add_child(lab)
	for _i in 10:
		await process_frame
	await choose(lab.select_tire,2)
	check(lab.tire_index==2,"tire dropdown updates model")
	await choose(lab.select_mode,1)
	check(lab.use_soft,"mode dropdown updates simulation")
	await choose(lab.select_mode,0)
	check(not lab.use_soft,"mode dropdown returns to hybrid")
	var slider: HSlider = lab.sliders["Launch speed (m/s)"]
	var rect := slider.get_global_rect()
	var start := rect.position+Vector2(rect.size.x*0.25, rect.size.y*0.5)
	var finish := rect.position+Vector2(rect.size.x*0.8, rect.size.y*0.5)
	await mouse(root,start,true)
	var motion := InputEventMouseMotion.new()
	motion.position = finish
	motion.global_position = finish
	motion.relative = finish-start
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	await process_frame
	await mouse(root,finish,false)
	check(lab.speed>11.0 and lab.speed<=16.0 and is_equal_approx(lab.speed,slider.value),"pointer drag sets launch speed")
	lab._event("ui_result",{"passed":checks-failures,"failed":failures})
	lab.queue_free()
	await process_frame
	print("UI RESULT: ",checks-failures," passed, ",failures," failed")
	quit(0 if failures==0 else 1)
