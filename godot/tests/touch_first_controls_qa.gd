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
var scroll_taps:=0
var requested_size:=Vector2i(1280,720)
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
		var before:=scroll.scroll_vertical
		await touch(start,9,true)
		await drag(end,9,end-start)
		await touch(end,9,false)
		print("TOUCH SCROLL ",i," ",before," -> ",scroll.scroll_vertical," target ",c.get_global_rect()," clipped ",visible_rect(c))
	return visible_rect(c).size.y>=44
func finish()->void:
	print("TOUCH FIRST QA ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--touch-qa-size="):
			var fields:=arg.trim_prefix("--touch-qa-size=").split("x")
			if fields.size()==2:requested_size=Vector2i(int(fields[0]),int(fields[1]))
	root.content_scale_size=requested_size
	root.size=requested_size
	await frames(5)
	var logical:Vector2=root.get_visible_rect().size
	print("TOUCH VIEWPORT ",logical," requested ",requested_size," physical window ",root.size)
	check(logical==Vector2(requested_size),"actual logical viewport equals requested review size")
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
	# Actual node_added fires for both objects, then they are genuinely
	# destroyed before the queued registration frame, as during terrain
	# scene construction. No Object reference should survive into defer.
	var registered_before:int=nav.touch_review.snapshot().registered
	var dead_control:=Button.new()
	root.add_child(dead_control)
	var dead_control_id:=dead_control.get_instance_id()
	dead_control.free()
	var dead_world_node:=Node3D.new()
	root.add_child(dead_world_node)
	var dead_world_id:=dead_world_node.get_instance_id()
	dead_world_node.free()
	check(not is_instance_id_valid(dead_control_id) and not is_instance_id_valid(dead_world_id),"actual Control and non-Control destroyed before deferred registration")
	await frames(5)
	check(nav.touch_review.snapshot().registered==registered_before,"no dead instance is registered; surviving real controls still tested below")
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
	var scroll_fixture:=ScrollContainer.new()
	scroll_fixture.position=Vector2(360,20)
	scroll_fixture.size=Vector2(230,130)
	scroll_fixture.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	layer.add_child(scroll_fixture)
	var scroll_content:=VBoxContainer.new()
	scroll_content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll_fixture.add_child(scroll_content)
	var scroll_card:=Button.new()
	scroll_card.text="SCROLL CARD"
	scroll_card.custom_minimum_size=Vector2(160,60)
	scroll_card.pressed.connect(func():scroll_taps+=1)
	scroll_content.add_child(scroll_card)
	var passive:=PanelContainer.new()
	passive.mouse_filter=Control.MOUSE_FILTER_STOP
	passive.custom_minimum_size=Vector2(160,120)
	scroll_content.add_child(passive)
	var tail:=Control.new()
	tail.custom_minimum_size=Vector2(100,400)
	scroll_content.add_child(tail)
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
		var allowed:=button(sheet,"Allowed")
		var cancel:=button(sheet,"CANCEL")
		var allowed_p:=visible_rect(allowed).get_center()
		var cancel_p:=visible_rect(cancel).get_center()
		await touch(allowed_p,0,true)
		await touch(cancel_p,1,true)
		await touch(cancel_p,1,false)
		await touch(allowed_p,0,false,true)
		check(is_instance_valid(nav.touch_review.get_node_or_null("TouchChoiceSheet")) and option.selected==0 and choices==0,"second finger cannot close pending first choice, canceled first selects nothing")
		await tap(allowed)
		check(option.selected==1 and choices==1,"actual original item_selected once, selected index matches")
	var card_p:=visible_rect(scroll_card).get_center()
	await touch(card_p,0,true)
	await drag(card_p-Vector2(0,28),0,Vector2(0,-28))
	await touch(card_p-Vector2(0,28),0,false)
	var first_scroll:=scroll_fixture.scroll_vertical
	check(first_scroll>=20 and scroll_taps==0,"actual raw drag on card scrolls without activating card")
	var passive_p:=visible_rect(passive).get_center()
	await touch(passive_p,0,true)
	await drag(passive_p-Vector2(0,32),0,Vector2(0,-32))
	await touch(passive_p-Vector2(0,32),0,false)
	check(scroll_fixture.scroll_vertical>=first_scroll+20 and scroll_taps==0,"actual raw drag on passive STOP container scrolls once")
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
	var back_button:=button(action_sheet,"BACK TO GAME")
	check(is_instance_valid(camera_button) and is_instance_valid(back_button) and visible_rect(camera_button).size.y>=44 and visible_rect(back_button).size.y>=44,"actual short/wide camera and fixed Back both reachable")
	if not is_instance_valid(camera_button) or not is_instance_valid(back_button) or visible_rect(camera_button).size.y<44 or visible_rect(back_button).size.y<44:finish();return
	var camera_p:=visible_rect(camera_button).get_center()
	var back_p:=visible_rect(back_button).get_center()
	await touch(camera_p,0,true)
	await touch(back_p,1,true)
	await touch(back_p,1,false)
	await touch(camera_p,0,false,true)
	check(game.camera_choice==camera_before and is_instance_valid(t.get_node_or_null("TouchActionsSheet")),"second touch cannot close action sheet or change camera during first owner")
	if not await tap(back_button):finish();return
	check(not is_instance_valid(t.get_node_or_null("TouchActionsSheet")),"real direct touch closes action sheet")
	if not await tap(action_toggle):finish();return
	await frames(4)
	action_sheet=t.get_node_or_null("TouchActionsSheet")
	camera_button=button(action_sheet,"CHANGE CAMERA")
	if not await tap(camera_button):finish();return
	check(game.camera_choice==(camera_before+1)%3 and game.get_instance_id()==original_id and game.state==0,"actual manual camera changes, same AIM and body")
	var hud:Variant=game.timing_hud
	var launch:Control=hud.set_button
	check(is_instance_valid(launch) and launch.is_visible_in_tree(),"actual existing timing launch target is visible")
	if is_instance_valid(launch):
		var aim_control:Control=hud.aim_dial
		var charge:Control=hud.charge_button
		var lr:=visible_rect(launch)
		var ar:=visible_rect(aim_control)
		var cr:=visible_rect(charge)
		check(lr.size.x>=44 and lr.size.y>=44 and ar.size.x>=44 and ar.size.y>=44 and cr.size.x>=44 and cr.size.y>=44,"actual aim, manual launch and charge targets meet logical floor")
		if lr.size.x<44 or lr.size.y<44 or ar.size.x<44 or ar.size.y<44 or cr.size.x<44 or cr.size.y<44:finish();return
		var shot_before:int=game.shot
		var aim_p:=ar.get_center()+Vector2(0,-ar.size.y*.25)
		await touch(aim_p,0,true)
		check(t.snapshot().active_finger==0,"actual custom aim dial claims shared finger owner")
		await touch(lr.get_center(),1,true)
		await touch(lr.get_center(),1,false)
		await drag(aim_p+Vector2(12,0),0,Vector2(12,0))
		await touch(aim_p+Vector2(12,0),0,false)
		check(game.state==0 and game.shot==shot_before and t.snapshot().active_finger==-1,"second raw touch during custom aim cannot launch; owner releases")
		await touch(cr.get_center(),0,true)
		check(hud.charging,"actual hold button begins charge")
		await touch(cr.get_center(),0,false,true)
		check(not hud.charging and game.state==0 and game.shot==shot_before,"canceled real charge cannot launch")
		if not await tap(launch):finish();return
		check(game.state==1 and game.shot==shot_before+1 and is_instance_valid(game.active_tire),"actual existing launch signal starts exactly one physical Bowling tire")
		if is_instance_valid(game.active_tire):
			var first_position:Vector3=game.active_tire.global_position
			for i in 20:await physics_frame
			check(game.state in [1,2] and is_instance_valid(game.active_tire) and game.active_tire.global_position.distance_to(first_position)>.05,"actual physical body advances")
	if not await tap(nav.main_menu_button):finish();return
	check(nav.hub.visible and paused,"actual visible Main Menu touch pauses")
	var card:Control=nav.hub.cards[2]
	var scroll_before:float=t.snapshot().scroll_distance_logical
	var needed_scroll:=visible_rect(card).size.y<44
	if not await scroll_to(card,nav.hub.scroll):
		check(false,"real raw scroll exposes current Bowling card");finish();return
	if needed_scroll:check(float(t.snapshot().scroll_distance_logical)>scroll_before,"actual Hub raw swipe advanced authoritative scroll; no hidden click")
	if not await tap(card):finish();return
	check(not nav.hub.visible and not paused and current_scene.get_instance_id()==original_id,"actual same mode card resumes same scene")
	print("TOUCH WITNESS ",JSON.stringify(t.snapshot()))
	finish()
