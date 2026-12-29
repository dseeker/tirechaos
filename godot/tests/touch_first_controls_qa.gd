extends SceneTree
## Actual engine InputEventScreenTouch/Drag transport: no simulated mouse,
## keyboard, signal emit or hidden pointer. Separate GUI transport fixture
## and genuine Bowling scene route; this is not physical iPad evidence.
var checks:=0
var failures:=0
var taps:=0
var toggle_count:=0
var choices:=0
var score_seen:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:=3)->void:
	for i in n:await process_frame
func touch(p:Vector2,index:int,pressed:bool,canceled:=false)->void:
	var e:=InputEventScreenTouch.new()
	e.position=p;e.index=index;e.pressed=pressed;e.canceled=canceled
	root.push_input(e,true)
	await frames(2)
func drag(p:Vector2,index:int,relative:Vector2)->void:
	var e:=InputEventScreenDrag.new()
	e.position=p;e.index=index;e.relative=relative
	root.push_input(e,true)
	await frames(2)
func visible_rect(c:Control)->Rect2:
	var r:=c.get_global_rect().intersection(root.get_visible_rect())
	var node:=c.get_parent()
	while node is Control:
		if node.clip_contents or node is ScrollContainer:r=r.intersection(node.get_global_rect())
		node=node.get_parent()
	return r
func tap(c:Control,index:=0)->bool:
	if not is_instance_valid(c) or not c.is_visible_in_tree():
		check(false,"actual visible touch target exists");return false
	var r:=visible_rect(c)
	print("TOUCH TARGET ",c.name," ",c.get_global_rect()," clipped ",r)
	if r.size.x<44 or r.size.y<44:
		check(false,"actual visible touch area >=44 logical units "+str(c.name));return false
	await touch(r.get_center(),index,true)
	await touch(r.get_center(),index,false)
	return true
func button(parent:Node,label:String)->Button:
	for n in parent.get_children():
		if n is Button and n.text==label:return n
		var nested:=button(n,label)
		if is_instance_valid(nested):return nested
	return null
func scroll_to(c:Control,scroll:ScrollContainer)->bool:
	for i in 12:
		if visible_rect(c).size.y>=44:return true
		var r:=visible_rect(scroll)
		if r.size.y<100:return false
		var sign_y:=1.0 if c.get_global_rect().position.y<r.position.y else -1.0
		var start:=r.get_center()
		var end:=start+Vector2(0,sign_y*r.size.y*.32)
		await touch(start,9,true)
		await drag(end,9,end-start)
		await touch(end,9,false)
	return visible_rect(c).size.y>=44
func finish()->void:
	print("TOUCH FIRST QA ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
func run()->void:
	var nav:Variant=root.get_node("ModeNavigation")
	var active:=ExperimentalFeatures.runtime_requested(&"touch_first_controls")
	var expected:bool="--touch-first-controls" in OS.get_cmdline_user_args() and "--no-touch-first-controls" not in OS.get_cmdline_user_args()
	check(active==expected,"session actual requested profile, explicit negative wins")
	check(is_instance_valid(nav.touch_review)==expected,"actual autoload touch review only active")
	if not expected:
		check(not is_instance_valid(nav.get_node_or_null("TouchFirstControls")),"ordinary/negative no UI adapter")
		finish();return
	check(not Input.emulate_mouse_from_touch and not Input.emulate_touch_from_mouse,"actual mouse/touch emulation OFF")
	if not is_instance_valid(nav.touch_review):finish();return
	var layer:=CanvasLayer.new()
	layer.layer=109
	root.add_child(layer)
	var shell:=VBoxContainer.new()
	layer.add_child(shell)
	shell.position=Vector2(20,20)
	shell.custom_minimum_size=Vector2(320,0)
	var a:=Button.new()
	a.text="RAW TAP"
	a.custom_minimum_size=Vector2(320,54)
	a.pressed.connect(func():taps+=1)
	shell.add_child(a)
	var toggle:=CheckButton.new()
	toggle.text="RAW TOGGLE"
	toggle.custom_minimum_size=Vector2(320,54)
	toggle.toggled.connect(func(_value):toggle_count+=1)
	shell.add_child(toggle)
	var slider:=HSlider.new()
	slider.custom_minimum_size=Vector2(320,54)
	slider.max_value=100
	shell.add_child(slider)
	var option:=OptionButton.new()
	option.custom_minimum_size=Vector2(320,54)
	option.add_item("Stock")
	option.add_item("Allowed")
	option.add_item("Disabled")
	option.set_item_disabled(2,true)
	option.item_selected.connect(func(_index):choices+=1)
	shell.add_child(option)
	await frames(6)
	await tap(a)
	check(taps==1,"actual raw tap invokes original pressed once")
	var p:=a.get_global_rect().get_center()
	await touch(p,0,true)
	await touch(p,1,true)
	await touch(p,1,false)
	await touch(p,0,false,true)
	check(taps==1,"second finger and canceled primary never activate")
	await touch(p,0,true)
	await drag(p+Vector2(0,80),0,Vector2(0,80))
	await touch(p+Vector2(0,80),0,false)
	check(taps==1,"drag away does not activate")
	await tap(toggle)
	check(toggle.button_pressed and toggle_count==1,"actual check toggle and signal once")
	var r:=slider.get_global_rect()
	await touch(r.position+Vector2(8,r.size.y*.5),0,true)
	await drag(r.position+Vector2(r.size.x*.75,r.size.y*.5),0,Vector2(r.size.x*.75-8,0))
	await touch(r.position+Vector2(r.size.x*.75,r.size.y*.5),0,false)
	check(absf(slider.value-75)<=1.0,"actual authoritative Range changes from touch drag")
	await tap(option)
	var sheet:Variant=nav.touch_review.get_node_or_null("TouchChoiceSheet")
	check(is_instance_valid(sheet),"actual touch choice sheet")
	if is_instance_valid(sheet):
		var disabled:=button(sheet,"Disabled")
		check(is_instance_valid(disabled) and disabled.disabled,"real disabled choice remains unavailable")
		await tap(disabled)
		check(option.selected==0 and choices==0,"disabled row cannot change authoritative choice")
		await tap(button(sheet,"Allowed"))
		check(option.selected==1 and choices==1,"actual original item_selected once, selected index matches")
	layer.queue_free()
	await frames(4)
	if failures>0:finish();return
	var result:=change_scene_to_file("res://scenes/tire_bowling.tscn")
	check(result==OK,"actual public Bowling scene loads")
	if result!=OK:finish();return
	await scene_changed
	await frames(8)
	var game:Variant=current_scene
	check(game.state==0 and not paused,"actual scene starts AIM")
	var original_id:int=game.get_instance_id()
	var camera_before:int=game.camera_choice
	var t:Variant=nav.touch_review
	var action_toggle:Control=t.get_node_or_null("TouchActionToggle")
	if not await tap(action_toggle):finish();return
	await frames(5)
	var action_sheet:Variant=t.get_node_or_null("TouchActionsSheet")
	check(is_instance_valid(action_sheet),"actual touch action sheet opens")
	if not is_instance_valid(action_sheet):finish();return
	var camera_button:=button(action_sheet,"CHANGE CAMERA")
	if not await tap(camera_button):finish();return
	check(game.camera_choice==(camera_before+1)%3 and game.get_instance_id()==original_id and game.state==0,"actual manual camera changes, same AIM and body")
	var hud:Variant=game.timing_hud
	var launch:Control=hud.set_button
	check(is_instance_valid(launch) and launch.is_visible_in_tree(),"actual existing timing launch target is visible")
	if is_instance_valid(launch):
		await tap(launch)
		check(game.state==1,"actual existing launch signal starts physical Bowling")
		for i in 20:await physics_frame
		check(game.state in [1,2],"actual physical run advances")
	if not await tap(nav.main_menu_button):finish();return
	check(nav.hub.visible and paused,"actual visible Main Menu touch pauses")
	var card:Control=nav.hub.cards[2]
	if not await scroll_to(card,nav.hub.scroll):
		check(false,"real raw scroll exposes current Bowling card");finish();return
	if not await tap(card):finish();return
	check(not nav.hub.visible and not paused and current_scene.get_instance_id()==original_id,"actual same mode card resumes same scene")
	print("TOUCH WITNESS ",JSON.stringify(t.snapshot()))
	finish()
