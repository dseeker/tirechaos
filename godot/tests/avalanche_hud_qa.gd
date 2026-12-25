extends SceneTree
## Actual scene layout + real Viewport mouse/keyboard input, no score injection.
## Headless checks do not claim visual acceptance; optional native captures use
## the same input flow and read actual renderer frames.
var game:AvalancheGame
var checks:=0
var failures:=0
var screenshot_dir:=""
func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):screenshot_dir=arg.trim_prefix("--capture-dir=")
	call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func frames(n:=2)->void:
	for i in n:await process_frame
func click_at(pos:Vector2,button:=MOUSE_BUTTON_LEFT,view:Viewport=null)->void:
	if view==null:view=root
	var motion:=InputEventMouseMotion.new()
	motion.position=pos
	motion.global_position=pos
	view.push_input(motion,true)
	await process_frame
	for pressed in [true,false]:
		var input:=InputEventMouseButton.new()
		input.button_index=button
		input.position=pos
		input.global_position=pos
		input.pressed=pressed
		view.push_input(input,true)
		await process_frame
func click(control:Control)->void:
	await click_at(control.get_global_rect().get_center())
func key(code:Key,view:Viewport=null)->void:
	if view==null:view=root
	for pressed in [true,false]:
		var input:=InputEventKey.new()
		input.keycode=code
		input.pressed=pressed
		view.push_input(input,true)
		await process_frame
func find_button(label:String)->Button:
	for n in game.control_dock.find_children("*","Button",true,false):
		if n.text==label:return n
	return null
func contained(control:Control,screen:Rect2)->bool:
	var rect:=control.get_global_rect()
	return screen.grow(.5).encloses(rect)
func layout_for(size:Vector2i)->void:
	root.size=size
	root.content_scale_size=size
	game._layout_hud()
	await frames(3)
	game._layout_hud()
	await frames(2)
	var viewport_size:=root.get_visible_rect().size
	var screen:=Rect2(Vector2.ZERO,viewport_size)
	var top_left:=game.title_card.get_global_rect()
	var top_right:=game.score_card.get_global_rect()
	var dock:=game.control_dock.get_global_rect()
	var nav:Node=root.get_node("ModeNavigation")
	var menu:Rect2=nav.main_menu_button.get_global_rect()
	var center:=Rect2(Vector2(viewport_size.x*.35,0),Vector2(viewport_size.x*.30,96))
	print("HUD SIZE requested=",size," logical=",viewport_size," title=",top_left," score=",top_right," dock=",dock," main_menu=",menu)
	check(viewport_size.x>0 and viewport_size.y>0,"actual viewport valid at %s"%size)
	check(contained(game.title_card,screen) and contained(game.score_card,screen) and contained(game.control_dock,screen),"all card rectangles remain on-screen at %s"%size)
	check(top_left.size.y<95 and top_right.size.y<95 and not top_left.intersects(center) and not top_right.intersects(center),"upper central map clear except universal menu at %s"%size)
	check(not top_left.intersects(menu) and not top_right.intersects(menu) and contained(nav.main_menu_button,screen),"main menu not overlapped at %s"%size)
	check(dock.size.y<165 and dock.size.x<viewport_size.x,"compact non-full-width planning dock at %s"%size)
	var inside:=true
	for n in game.control_dock.find_children("*","Button",true,false):
		if n.is_visible_in_tree() and not contained(n,screen):inside=false
	check(inside,"all visible actionable controls within viewport at %s"%size)
func capture(name:String)->void:
	if screenshot_dir.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var err:=im.save_png(screenshot_dir.path_join(name+".png"))
	check(err==OK,"native renderer snapshot "+name)
func run()->void:
	if not screenshot_dir.is_empty():DirAccess.make_dir_recursive_absolute(screenshot_dir)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	game=load("res://scenes/avalanche.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	await frames(3)
	for size in [Vector2i(1600,900),Vector2i(1280,800),Vector2i(1920,810),Vector2i(1280,720)]:await layout_for(size)
	await layout_for(Vector2i(1600,900))
	await capture("01-planning")
	# Actual OptionButton click opens a popup. Keyboard confirmation is UI
	# navigation rather than emitting item_selected or changing map directly.
	var popup:=game.map_menu.get_popup()
	var observed:Dictionary={"opened":false}
	popup.about_to_popup.connect(func():observed.opened=true)
	await click(game.map_menu)
	check(observed.opened,"map dropdown popup event from real mouse click")
	if popup.visible:
		popup.set_focused_item(1)
		await key(KEY_ENTER,popup)
	await frames(3)
	check(game.map_id==1,"real map popup selection changes map")
	await click(find_button("CLEAR"))
	check(game.layout.is_empty(),"clear button empties actual layout")
	var placed:=false
	for p in [Vector2(12,0),Vector2(8,3),Vector2(15,-3),Vector2(6,-6),Vector2(18,6)]:
		var pos:=game.camera.unproject_position(Vector3(p.x,0,p.y))
		if not game._hud_covers(pos) and game._valid_site(p,game.brush):
			await click_at(pos)
			if game.layout.size()==1:
				placed=true
				await click_at(pos,MOUSE_BUTTON_RIGHT)
				break
	check(placed,"unobstructed map accepts real mouse placement")
	check(game.layout.is_empty(),"right click removes actual placed obstacle")
	await click_at(game.title_card.get_global_rect().get_center())
	check(game.layout.is_empty(),"HUD click does not place hidden map obstacle")
	await click(find_button("EXAMPLE"))
	check(not game.layout.is_empty(),"real example button builds map layout")
	await click(game.release_button)
	check(game.phase=="COUNTDOWN","real release button begins countdown")
	for i in 1200:
		await physics_frame
		if game.phase=="RELEASE":break
	check(game.phase=="RELEASE","real countdown reaches physical release")
	await frames(3)
	check(not game.planning_group.visible and game.control_dock.size.y<100,"running tools collapsed to slim dock")
	check(game.camera_button.visible and game.stop_button.visible and not game.replay_button.visible,"live camera and Stop clickable, highlight hidden until results")
	await capture("02-running")
	var old_view:=game.camera_view
	await key(KEY_C)
	check(game.camera_view==(old_view+1)%game.STORM_VIEWS.size(),"manual C changes actual live camera")
	old_view=game.camera_view
	await click(game.camera_button)
	check(game.camera_view==(old_view+1)%game.STORM_VIEWS.size(),"camera button changes actual live camera")
	var nav:Node=root.get_node("ModeNavigation")
	await click(nav.main_menu_button)
	check(nav.menu_open and nav.hub.visible and paused and current_scene==game,"real main menu click pauses storm without replacing it")
	await key(KEY_ESCAPE)
	check(not nav.menu_open and not paused and current_scene==game,"actual Escape back resumes same storm")
	for i in 72000:
		await physics_frame
		if game.phase=="RESULTS":break
	check(game.phase=="RESULTS","100-tire run genuinely reaches results")
	if game.phase=="RESULTS":
		await frames(2)
		check(game.replay_button.visible and game.results_label.visible,"results expose score details and highlight")
		await capture("03-results")
		await click(game.new_plan_button)
		check(game.phase=="PLANNING","real New Plan button returns to setup")
		var prior_runs:int=game.local_record().get("runs",0)
		await click(game.release_button)
		for i in 1200:
			await physics_frame
			if game.phase=="RELEASE" and game.released>0:break
		await click(game.stop_button)
		check(game.phase=="RESULTS" and game.result.finish_reason=="PLAYER STOP" and game.local_record().get("runs",0)==prior_runs,"real Stop button ends only this run without fabricated record")
	print("AVALANCHE HUD QA %d assertions, %d failures"%[checks,failures])
	quit(failures)
