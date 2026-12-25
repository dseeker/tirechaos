extends SceneTree
# Native UI regression. Actual baseline or patched scene, actual viewport
# sizes, root-viewport mouse hit testing and keyboard navigation. Capture
# eligibility fixture is read-only and never scores a synthetic result.
var checks:=0
var failures:=0
var baseline:=false
var output:=""
var nav:Node
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func frames(n:int)->void:
	for i in n:await process_frame
func ticks(n:int)->void:
	for i in n:await physics_frame
func key(k:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=k;e.pressed=true
	Input.parse_input_event(e)
	await process_frame
	e=InputEventKey.new();e.keycode=k
	Input.parse_input_event(e)
	await process_frame
func click(control:Control)->void:
	var p:=control.get_global_rect().get_center()
	# Root viewport local coordinates preserve hit testing even when
	# desktop stretch/letterboxing changes the physical window size.
	var down:=InputEventMouseButton.new()
	down.button_index=MOUSE_BUTTON_LEFT;down.position=p;down.global_position=p;down.pressed=true
	root.push_input(down,true)
	await process_frame
	var up:=InputEventMouseButton.new()
	up.button_index=MOUSE_BUTTON_LEFT;up.position=p;up.global_position=p
	root.push_input(up,true)
	await process_frame
func resize_window(d:Vector2i)->void:
	DisplayServer.window_set_position(Vector2i.ZERO)
	DisplayServer.window_set_size(d)
	await frames(12)
	check(DisplayServer.window_get_size()==d,"actual native window %dx%d"%[d.x,d.y])
func snap(id:String)->void:
	if output.is_empty():return
	RenderingServer.render_loop_enabled=true
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	check(im.save_png(output.path_join(id+".png"))==OK and not im.is_empty(),"actual logical viewport capture "+id+" "+str(im.get_size()))
	# Optional additional screenshot of the exact native window rectangle.
	# This is a true X11 client area capture, including actual letterboxing,
	# not a rescaled/edited screenshot of the logical viewport.
	var screen_index:=DisplayServer.window_get_current_screen()
	var screen:=DisplayServer.screen_get_image(screen_index)
	if is_instance_valid(screen) and not screen.is_empty():
		var rect:=Rect2i(DisplayServer.window_get_position()-DisplayServer.screen_get_position(screen_index),DisplayServer.window_get_size())
		if Rect2i(Vector2i.ZERO,screen.get_size()).encloses(rect):
			var window:=screen.get_region(rect)
			check(window.save_png(output.path_join(id+"-window.png"))==OK and window.get_size()==rect.size,"actual native client-area capture "+id+" "+str(window.get_size()))
		else:print("Physical capture unavailable: window outside screen ",rect," screen ",screen.get_size())
	else:print("Physical capture unavailable: DisplayServer has no screen image.")
	RenderingServer.render_loop_enabled=false
func load_game(path:String)->void:
	change_scene_to_file(path)
	await scene_changed
	await ticks(8)
func navigation(label:String)->void:
	var original:=current_scene
	check(nav.main_menu_button.visible,label+" menu button visible")
	await click(nav.main_menu_button)
	check(paused and nav.hub.visible,label+" actual mouse hit test opens Main Menu")
	await key(KEY_ESCAPE)
	check(not paused and not nav.hub.visible and current_scene==original,label+" Escape returns same scene")
	await key(KEY_F8)
	check(paused and nav.hub.visible,label+" F8 opens Main Menu")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	check(paused and nav.pause_panel.visible,label+" Escape pause opens")
	await click(nav.resume_button)
	check(not paused and not nav.pause_panel.visible and current_scene==original,label+" mouse resume preserves scene")
func career_geometry(g:Node,label:String)->void:
	var mission:Rect2=g.mission_status.get_global_rect()
	var equip:Rect2=g.powerup_status.get_global_rect()
	var menu:Rect2=nav.main_menu_button.get_global_rect()
	print("CAREER GEOMETRY ",label," root=",root.get_visible_rect().size," mission=",mission," equip=",equip," menu=",menu," overlaps=",mission.intersects(equip))
	if baseline:return
	var stats:Rect2=g.career_objectives.get_global_rect()
	var stack:Rect2=g.objective_column.get_global_rect()
	var hud_size:Vector2=g.hud_art.size
	var fit:=minf(hud_size.x/1280.0,hud_size.y/720.0)
	var span:=Vector2(534.0*fit+12.0,hud_size.x-330.0*fit-12.0)
	print("CAREER STACK ",stack," objectives=",stats," safe=",span)
	check(not mission.intersects(stats) and not mission.intersects(equip) and not stats.intersects(equip),label+" three distinct objective/equip lines")
	check(stack.position.x>=span.x-.5 and stack.end.x<=span.y+.5,label+" stack lies between actual HUD ribbon bounds")
	check(not stack.intersects(menu),label+" objectives and navigation never intersect")
	check(g.career_objectives.text==g.career_hits.status() and not g.powerup_status.text.is_empty(),label+" all objective and equip data retained")
	for item in [g.mission_status,g.career_objectives,g.powerup_status]:
		check(item.get_visible_line_count()==item.get_line_count(),label+" full line visible: "+item.text)
func everest_geometry(g:Node,label:String)->void:
	var status:Rect2=g.controls.get_global_rect()
	var picker:Rect2=g.tire_picker.get_global_rect()
	var menu:Rect2=nav.main_menu_button.get_global_rect()
	print("EVEREST GEOMETRY ",label," root=",root.get_visible_rect().size," status=",status," picker=",picker," menu=",menu," overlaps=",status.intersects(menu))
	if baseline:return
	check(not status.intersects(menu) and not picker.intersects(menu),label+" status and tire picker avoid menu")
	check(not status.intersects(picker) and picker.position.y>=status.end.y,label+" tire picker follows wrapped status")
	check(menu.end.x<=root.get_visible_rect().size.x+.5 and menu.position.x>=0,label+" menu within viewport")
	check(g.controls.get_visible_line_count()==g.controls.get_line_count(),label+" all status and controls text visible")
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a=="--hud-before":baseline=true
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
	if DisplayServer.get_name()=="headless":print("This regression requires a real native viewport.");quit(2);return
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	nav=root.get_node("ModeNavigation")
	var sizes:=[Vector2i(1600,900),Vector2i(1280,720),Vector2i(1920,810)]
	await load_game("res://scenes/descent_next_gen.tscn")
	var game:=current_scene
	for d in sizes:
		var label:="%dx%d"%[d.x,d.y]
		await resize_window(d)
		career_geometry(game,label)
		await snap("career-ready-"+label)
		await navigation("career "+label)
	await resize_window(sizes[0])
	await key(KEY_SPACE)
	await ticks(55)
	check(game.state=="RUNNING","career real default launch")
	career_geometry(game,"1600x900 running")
	await snap("career-running-1600x900")
	await load_game("res://scenes/everest_nextgen_stage.tscn")
	game=current_scene
	var profile:=CareerProgress.new()
	for i in 5:
		profile.clean_stars[i]=2
		profile.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	profile.selected_tire="tractor"
	game.use_profile(profile,CareerProgress.Mode.CAREER,true)
	await ticks(12)
	check(game.state=="READY","Everest read-only earned-stage fixture")
	for d in sizes:
		var label:="%dx%d"%[d.x,d.y]
		await resize_window(d)
		everest_geometry(game,label)
		await snap("everest-ready-"+label)
		await navigation("Everest "+label)
	await resize_window(sizes[0])
	check(game.launch(24,90),"Everest actual tractor launch")
	await ticks(240)
	everest_geometry(game,"1600x900 running")
	await snap("everest-running-1600x900")
	print("HUD OBJECTIVE QA baseline=",baseline," ",checks," assertions, ",failures," failures")
	quit(1 if failures>0 else 0)
