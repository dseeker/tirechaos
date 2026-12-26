extends SceneTree
# Actual Creator scene, controls and pointer/keyboard events. No synthetic
# score, save, run completion, or campaign loading; small sandbox terrain.
var tests:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:=6)->void:
	for i in n:await process_frame
func contained(c:Control,bounds:Rect2)->bool:
	return is_instance_valid(c) and c.is_visible_in_tree() and bounds.grow(1.0).encloses(c.get_global_rect())
func click(p:Vector2)->void:
	var motion:=InputEventMouseMotion.new();motion.position=p;motion.global_position=p;root.push_input(motion,true);await frames(2)
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new();event.position=p;event.global_position=p;event.button_index=MOUSE_BUTTON_LEFT;event.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;event.pressed=pressed;root.push_input(event,true);await frames(2)
func key(code:Key)->void:
	for pressed in [true,false]:
		var event:=InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.pressed=pressed;root.push_input(event,true);await frames(2)
func run()->void:
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var game:ChaosCreator=load("res://scenes/chaos_creator.tscn").instantiate()
	root.add_child(game);current_scene=game
	await frames(9)
	var back:Button
	for node in game.find_children("*","Button",true,false):
		if node.text=="BACK TO CAMPAIGN":back=node;break
	var scroll:=game.find_child("CreatorEditorScroll",true,false) as ScrollContainer
	check(is_instance_valid(back),"actual Creator back action exists")
	for dimensions in [Vector2i(1600,900),Vector2i(1280,720),Vector2i(960,540)]:
		root.content_scale_size=dimensions;root.size=dimensions;await frames(10)
		var bounds:=root.get_visible_rect()
		print("CREATOR RECT ",dimensions," viewport=",bounds," launch=",game.launch_button.get_global_rect()," back=",back.get_global_rect()," code=",game.code_field.get_global_rect())
		check(contained(game.launch_button,bounds) and contained(back,bounds),"launch and back remain inside viewport "+str(dimensions))
		var scroll_ok:=false
		if is_instance_valid(scroll):
			game.code_field.grab_focus();await frames(8)
			scroll_ok=scroll.follow_focus and contained(game.code_field,bounds) and scroll.get_global_rect().grow(1.0).encloses(game.code_field.get_global_rect())
		check(scroll_ok,"portable code field reachable by actual keyboard focus in tools scroller "+str(dimensions))
		if is_instance_valid(scroll):
			# Test a fresh focus arrival at each viewport, not grab_focus
			# on an already-focused field which emits no new focus signal.
			game.code_field.release_focus();scroll.scroll_vertical=0;await frames(3)
	# On a short real viewport, the fixed launch button must receive a
	# pointer event and run an actual body, not click through and place props.
	check(game.add_object(0,4,0),"actual editor places one legal crate")
	var bounds:=root.get_visible_rect()
	if contained(game.launch_button,bounds):
		await click(game.launch_button.get_global_rect().get_center());await frames(3)
	else:print("BASELINE launch button cannot be clicked: outside viewport")
	check(game.running and game.launches==1 and is_instance_valid(game.tire) and game.layout.size()==1,"actual pointer launch exactly once with no click-through placement")
	var panel:=game.find_child("CreatorEditorPanel",true,false) as PanelContainer
	check(is_instance_valid(scroll) and not scroll.visible and is_instance_valid(panel) and panel.size.y<300 and contained(game.launch_button,bounds) and contained(back,bounds),"live Creator withdraws tools and keeps stop/back accessible")
	if game.running and contained(game.launch_button,bounds):
		await click(game.launch_button.get_global_rect().get_center());await frames(5)
	check(not game.running and game.launches==1 and game.layout.size()==1 and is_instance_valid(scroll) and scroll.visible,"actual stop restores editor tools and preserves layout")
	if is_instance_valid(scroll):
		game.code_field.grab_focus();await frames(5);game.code_field.release_focus()
	var nav:CanvasLayer=root.get_node("ModeNavigation")
	await key(KEY_F8)
	check(nav.menu_open and nav.hub.visible and paused,"actual F8 opens global mode selection from Creator")
	await key(KEY_ESCAPE)
	check(not nav.menu_open and not paused and current_scene==game and game.layout.size()==1,"actual Escape resumes same editor and preserves placed object")
	print("CREATOR EDITOR REACHABILITY ",tests-bad,"/",tests)
	quit(bad)
