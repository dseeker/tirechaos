extends SceneTree
# Diagnostic only: exact before/after real scene and real GUI events.
var after:=false
var output:=""
var checks:=0
var fails:=0
var nav:Node
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->bool:
	checks+=1;print(("PASS " if ok else "FAIL ")+label)
	if not ok:fails+=1
	return ok
func stop()->void:
	print("ATLAS NATIVE GUI QA ",checks," checks, ",fails," failures")
	RenderingServer.render_loop_enabled=true;quit(1 if fails else 0)
func frames(n:int=2)->void:
	for i in n:await process_frame
func ticks(n:int=2)->void:
	for i in n:await physics_frame
func native_point(pos:Vector2)->Vector2:
	return Vector2(DisplayServer.window_get_position())+pos*Vector2(DisplayServer.window_get_size())/root.get_visible_rect().size
func move_native(pos:Vector2)->void:
	var screen:=native_point(pos)
	var result:=OS.execute("xdotool",["mousemove",str(roundi(screen.x)),str(roundi(screen.y))])
	await frames(3)
	print("X11 MOVE desired=",pos," observed=",root.get_mouse_position()," status=",result," focused=",DisplayServer.window_is_focused())
func click_at(pos:Vector2)->void:
	await move_native(pos)
	var down:=OS.execute("xdotool",["mousedown","1"]);await frames(3)
	var observed_down:=Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var up:=OS.execute("xdotool",["mouseup","1"]);await frames(3)
	print("X11 CLICK desired=",pos," down/up=",down,"/",up," observed_down=",observed_down," observed_up=",not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
func click(control:Control)->void:await click_at(control.get_global_rect().get_center())
func key(k:Key)->void:
	var symbol:="Escape" if k==KEY_ESCAPE else "F7"
	var result:=OS.execute("xdotool",["key",symbol]);await frames(3)
	print("X11 KEY ",symbol," status=",result)
func wheel(pos:Vector2,direction:MouseButton)->void:
	await move_native(pos)
	var result:=OS.execute("xdotool",["click","5" if direction==MOUSE_BUTTON_WHEEL_DOWN else "4"])
	await frames(3);print("X11 WHEEL status=",result)
func reveal(control:Control,scroll:ScrollContainer)->bool:
	var rect:=scroll.get_global_rect()
	for i in 35:
		if rect.has_point(control.get_global_rect().get_center()):return true
		await wheel(rect.get_center(),MOUSE_BUTTON_WHEEL_DOWN if control.get_global_rect().get_center().y>rect.end.y else MOUSE_BUTTON_WHEEL_UP)
	return false
func card(index:int)->bool:
	var b:Button=nav.hub.cards[index]
	if not await reveal(b,nav.hub.scroll):return false
	await click(b);return true
func slider(s:HSlider,f:float)->void:
	var r:=s.get_global_rect()
	await click_at(Vector2(lerpf(r.position.x+5.,r.end.x-5.,clampf(f,0.,1.)),r.get_center().y))
func snap(label:String)->bool:
	RenderingServer.render_loop_enabled=true
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image();var result:=im.save_png(output.path_join(label+".png"))
	RenderingServer.render_loop_enabled=false
	return result==OK and im.get_width()>=800 and im.get_height()>=450
func wait_stage(target:int)->Node3D:
	for i in 500:
		await process_frame
		var g:=current_scene
		if is_instance_valid(g) and g.has_method("explore_stage_index") and int(g.call("explore_stage_index"))==target and g.get("state")=="READY" and is_instance_valid(g.get("exploration_panel")) and g.exploration_panel.visible:return g
	return null
func map_click(p:Node,q:Vector2)->void:
	var r:Rect2=p.map.image_rect
	var uv:Vector2=(q-p.map.view_bounds.position)/p.map.view_bounds.size
	await click_at(p.map.global_position+r.position+uv*r.size)
func choose(p:Node,picker:Node,index:int)->bool:
	await click(picker.open_button)
	await frames(3)
	if not is_instance_valid(p.choice_overlay):return false
	var original:int=picker.selected
	var row:Button=p.choice_rows[index]
	if not await reveal(row,p.choice_scroll):return false
	if picker.selected!=original or not is_instance_valid(p.choice_overlay):return false
	await click(row);await frames(3)
	return picker.selected==index and not is_instance_valid(p.choice_overlay)
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a=="--atlas-candidate":after=true
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
	if not check(DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="gl_compatibility" and WorldPreviewProfile.active() and not output.is_empty(),"actual native Compatibility GUI full preview world"):stop();return
	DirAccess.make_dir_recursive_absolute(output)
	# Xvfb has no desktop WM; explicitly focus the actual X11 client and
	# use one consistent OS pointer event chain, not mixed Viewport events.
	var window_id:=DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE)
	var focused:=OS.execute("xdotool",["windowfocus",str(window_id)])
	await frames(4)
	print("X11 FOCUS window=",window_id," status=",focused," focused=",DisplayServer.window_is_focused())
	if not check(focused==0 and DisplayServer.window_is_focused(),"actual X11 client focus, all interaction via OS events"):stop();return
	RenderingServer.render_loop_enabled=false
	var profile:=CareerProgress.new()
	if not check(not FileAccess.file_exists(CareerProgress.SAVE_PATH) and profile.save_profile()==OK,"isolated normal career profile seeded"):stop();return
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH)
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed;await ticks(3)
	nav=root.get_node("ModeNavigation");await frames(3)
	await click(nav.main_menu_button);await frames(3)
	if not check(nav.hub.visible,"actual Main Menu click"):stop();return
	if not check(await card(11),"actual Free Exploration card mouse input"):stop();return
	var g:=await wait_stage(0)
	if not check(is_instance_valid(g) and g.career.exploring() and g.career.read_only,"actual Irish atlas in read-only session"):stop();return
	await ticks(3)
	var panel:Node=g.exploration_panel
	if not check(await snap("01-atlas"),"actual native atlas frame"):stop();return
	var viewport:=root.get_visible_rect()
	print("ATLAS RECT logical=",viewport," zoom=",panel.zoom_slider.get_global_rect()," confirm=",panel.confirm_button.get_global_rect()," cancel=",panel.cancel_button.get_global_rect()," native=",DisplayServer.window_get_size()," source_variant=",after)
	if not after:
		print("BEFORE zoom_enclosed=",viewport.encloses(panel.zoom_slider.get_global_rect())," confirm_enclosed=",viewport.encloses(panel.confirm_button.get_global_rect()))
		stop();return
	if not check(viewport.encloses(panel.zoom_slider.get_global_rect()) and viewport.encloses(panel.fit_button.get_global_rect()) and viewport.encloses(panel.confirm_button.get_global_rect()) and viewport.encloses(panel.cancel_button.get_global_rect()),"all map zoom/fit/confirm/return controls fully inside actual viewport"):stop();return
	var starting:Vector3=g.tire.position
	await slider(panel.zoom_slider,.4)
	if not check(panel.map.zoom>1. and g.tire.position.distance_to(starting)<.01,"actual zoom click changes atlas but never tire"):stop();return
	await click(panel.fit_button)
	if not check(is_equal_approx(panel.map.zoom,1.),"actual Full Map click restores zoom"):stop();return
	var old:int=panel.tire_picker.selected
	var old_id:String=g.career.selected_id
	if not check(await reveal(panel.hint_label,panel.controls_scroll) and panel.tire_picker.selected==old and g.tire.position.distance_to(starting)<.01,"actual settings wheel reveals instructions without selecting or moving tire"):stop();return
	if not check(await reveal(panel.tire_picker.open_button,panel.controls_scroll),"actual wheel returns to tire selector"):stop();return
	await click(panel.tire_picker.open_button);await frames(3)
	if not check(is_instance_valid(panel.choice_overlay) and panel.choice_rows.size()==15,"actual tire button opens visible same-layer list"):stop();return
	if not check(await snap("02-chooser"),"actual accessible chooser frame"):stop();return
	var before_scroll:int=panel.choice_scroll.scroll_vertical
	if not check(await reveal(panel.choice_rows[14],panel.choice_scroll) and panel.choice_scroll.scroll_vertical>before_scroll and panel.tire_picker.selected==old and is_instance_valid(panel.choice_overlay),"actual list wheel reveals largest tire without accidental selection"):stop();return
	if not check(await snap("03-scrolled-list"),"actual scrolled chooser frame"):stop();return
	await click(panel.choice_rows[14]);await frames(2)
	print("X11 CHOICE RESULT draft=",panel.tire_picker.selected," career=",g.career.selected_id," prior=",old_id," overlay=",is_instance_valid(panel.choice_overlay)," drift=",g.tire.position.distance_to(starting))
	if not check(panel.tire_picker.selected==14 and g.career.selected_id==old_id and not is_instance_valid(panel.choice_overlay) and g.tire.position.distance_to(starting)<.01,"actual visible final tire row selects draft only, no tire or career mutation"):stop();return
	await click(panel.tire_picker.previous_button)
	if not check(panel.tire_picker.selected==13,"actual previous choice button"):stop();return
	await click(panel.tire_picker.open_button);await frames(2)
	await key(KEY_ESCAPE)
	if not check(panel.visible and not is_instance_valid(panel.choice_overlay) and panel.tire_picker.selected==13,"actual Escape closes only choice list without changing selection"):stop();return
	if not check(await reveal(panel.stage_picker.open_button,panel.controls_scroll) and await choose(panel,panel.stage_picker,1) and not panel.stage_button.disabled,"actual mountain choice list selects Highland"):stop();return
	await click(panel.stage_button)
	g=await wait_stage(1)
	if not check(is_instance_valid(g),"actual Load Mountain changes to real Highland atlas"):stop();return
	panel=g.exploration_panel
	await ticks(3)
	if not check(await snap("04-highland-atlas"),"actual second mountain atlas capture"):stop();return
	if not check(await reveal(panel.tire_picker.open_button,panel.controls_scroll) and await choose(panel,panel.tire_picker,CareerProgress.TIRE_IDS.find("mini_car")),"actual tire row on second mountain"):stop();return
	var world:Node3D=g.world
	var original:Vector3=g.tire.position
	var b:Rect2=panel.map.full_bounds
	await map_click(panel,b.position+Vector2(b.size.x*.000001,b.size.y*.5))
	if not check(panel.confirm_button.disabled and "edge" in panel.status.text.to_lower() and original.distance_to(g.tire.position)<.01,"actual unsafe map edge click rejects placement"):stop();return
	var spec:=CareerTireArt.lookup("mini_car")
	var placed:=false
	var chosen:=Vector2.ZERO
	for z in [.72,.24,.52,.86,.37,.14,.67]:
		for x in [.64,.32,.82,.16,.51,.73]:
			var q:=b.position+b.size*Vector2(x,z)
			if q.distance_to(Vector2(original.x,original.z))<minf(150.,b.size.length()*.18) or not FreeExplorePlacement.unsafe(world,q,spec).is_empty():continue
			await map_click(panel,q)
			if panel.confirm_button.disabled:continue
			chosen=panel.map.selected
			await click(panel.confirm_button)
			for i in 90:
				await physics_frame
				if not panel.busy:break
			if not panel.visible and g.career.selected_id=="mini_car":
				placed=true;break
		if placed:break
	if not check(placed and g.tire.freeze and Vector2(g.tire.position.x,g.tire.position.z).distance_to(chosen)<.05,"actual native map click and Confirm relocate real tire"):stop();return
	print("ACTUAL ATLAS SEAT original=",original," chosen=",g.tire.position)
	if not check(await snap("05-ready"),"actual confirmed tire frame"):stop();return
	var initial:Vector3=g.tire.position
	var normal:Vector3=world.normal_at(initial.x,initial.z);var toward:=Vector2(normal.x,normal.z).normalized()
	if toward.length_squared()<.2:toward=Vector2.RIGHT
	var yaw:=atan2(toward.y,toward.x)
	var desired:=rad_to_deg(yaw) if g.aim_slider.min_value<0. else fposmod(rad_to_deg(yaw)+90.,360.)
	await slider(g.aim_slider,(desired-g.aim_slider.min_value)/(g.aim_slider.max_value-g.aim_slider.min_value));await slider(g.power_slider,.55)
	await click(g.launch_button)
	if not check(g.state=="RUNNING" and not g.tire.freeze,"actual visible launch button starts physical descent"):stop();return
	await ticks(90)
	if not check(g.tire.position.distance_to(initial)>.15,"actual solver moves confirmed tire"):stop();return
	await click(nav.main_menu_button);await frames(3)
	if not check(nav.hub.visible,"actual menu access remains available during exploration"):stop();return
	if not check(await card(0),"actual Descent card exits free mode"):stop();return
	for i in 500:
		await process_frame
		if is_instance_valid(current_scene) and current_scene!=g and current_scene.scene_file_path in ["res://scenes/descent.tscn","res://scenes/descent_next_gen.tscn"]:break
	var ordinary:=current_scene
	check(is_instance_valid(ordinary) and ordinary!=g and not bool(ordinary.get("exploration_mode")) and not ordinary.career.exploring() and FileAccess.get_sha256(CareerProgress.SAVE_PATH)==before,"actual normal career restored; original saved bytes unchanged")
	stop()
