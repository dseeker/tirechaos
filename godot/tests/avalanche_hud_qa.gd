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
	# PopupMenu is an independent embedded Window, not a Control in the
	# root viewport. Do not assign focused_item or emit item_selected.
	var popup:=game.map_menu.get_popup()
	var observed:Dictionary={"opened":false,"id":-1}
	popup.about_to_popup.connect(func():observed.opened=true)
	popup.id_pressed.connect(func(id):observed.id=id)
	await click(game.map_menu)
	await frames(2)
	print("POPUP OPEN ",popup.visible," position=",popup.position," size=",popup.size," focused=",popup.get_focused_item()," root_embedded=",root.gui_embed_subwindows," renderer=",RenderingServer.get_current_rendering_method())
	check(observed.opened and popup.visible,"map dropdown popup event from real mouse click")
	var selected_point:=Vector2.INF
	if popup.visible and root.gui_embed_subwindows and popup.item_count==StormRegion.NAMES.size():
		# Equal-height same-font, nonseparator map items. The center of row
		# index 1 derives from the actual popup size and item count. Its position is
		# in the root viewport coordinates (root logical==framebuffer here).
		# Route the pointer through the root Window exactly like player input;
		# a direct child Viewport push_input bypasses popup window routing.
		selected_point=Vector2(popup.position)+Vector2(float(popup.size.x)*.5,float(popup.size.y)*1.5/float(popup.item_count))
		print("POPUP POINTER row=1 count=",popup.item_count," point=",selected_point)
		await click_at(selected_point)
	await frames(3)
	print("POPUP SELECT point=",selected_point," signal=",observed.id," map=",game.map_id," selected=",game.map_menu.selected," visible=",popup.visible)
	check(selected_point.is_finite() and observed.id==1 and game.map_id==1 and game.map_menu.selected==1 and not popup.visible,"real map popup selection changes map and closes popup")
	await click(find_button("CLEAR"))
	check(game.layout.is_empty() and game.targets.is_empty() and game.budget_used==0,"clear button empties actual layout and bodies")
	var placed:=false
	var removed:=false
	for p in [Vector2(12,0),Vector2(8,3),Vector2(15,-3),Vector2(6,-6),Vector2(18,6),Vector2(24,0),Vector2(30,0)]:
		# The selected map is sloped: y=0 isn't the visible ground. Project
		# actual surface and verify the same physics-ray-snapped site the
		# gameplay mouse handler uses, never call place/remove directly.
		var height:float=game.ground_height(p.x,p.y)
		var pos:=game.camera.unproject_position(Vector3(p.x,height,p.y))
		var ray_site:Vector2=game._pointer_site(pos)
		print("PLANNING POINTER authored=",p," height=",height," screen=",pos," ray=",ray_site," hud=",game._hud_covers(pos))
		if root.get_visible_rect().has_point(pos) and not game._hud_covers(pos) and ray_site.is_finite() and game._valid_site(ray_site,game.brush):
			await click_at(pos)
			if game.layout.size()==1 and game.targets.size()==1:
				var entry:Dictionary=game.layout[0]
				placed=Vector2(entry.x,entry.z).is_equal_approx(ray_site) and game.budget_used>0
				await physics_frame
				var target:RigidBody3D=game.targets[0]
				var remove_pos:=game.camera.unproject_position(target.global_position)
				if root.get_visible_rect().has_point(remove_pos) and not game._hud_covers(remove_pos):
					await click_at(remove_pos,MOUSE_BUTTON_RIGHT)
					removed=game.layout.is_empty() and game.targets.is_empty() and game.budget_used==0
				break
	check(placed,"unobstructed map accepts real mouse placement")
	check(placed and removed,"right click removes actual placed obstacle")
	await click_at(game.title_card.get_global_rect().get_center())
	check(removed and game.layout.is_empty() and game.targets.is_empty(),"HUD click does not place hidden map obstacle")
	if "--planning-only" in OS.get_cmdline_user_args():
		await capture("02-planning-cleared")
		print("AVALANCHE PLANNING POINTER QA %d assertions, %d failures"%[checks,failures])
		quit(failures)
		return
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
