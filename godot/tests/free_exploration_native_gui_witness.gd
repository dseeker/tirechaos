extends SceneTree
# Diagnostic only. Actual native GUI events, no direct gameplay method calls,
# position/heading assignment, signal emits, or synthetic physics.
var stage:=0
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
	print("EXPLORATION GUI WITNESS stage=",stage," checks=",checks," failures=",fails)
	RenderingServer.render_loop_enabled=true
	quit(1 if fails else 0)
func frames(n:int=2)->void:
	for i in n:await process_frame
func ticks(n:int=2)->void:
	for i in n:await physics_frame
func click_at(pos:Vector2,viewport:Viewport=null)->void:
	if viewport==null:viewport=root
	var down:=InputEventMouseButton.new()
	down.button_index=MOUSE_BUTTON_LEFT;down.position=pos;down.global_position=pos;down.pressed=true
	viewport.push_input(down,true);await process_frame
	var up:=InputEventMouseButton.new()
	up.button_index=MOUSE_BUTTON_LEFT;up.position=pos;up.global_position=pos
	viewport.push_input(up,true);await process_frame
func click(control:Control)->void:await click_at(control.get_global_rect().get_center())
func key(k:Key,viewport:Viewport=null)->void:
	if viewport==null:viewport=root
	var e:=InputEventKey.new();e.keycode=k;e.pressed=true
	viewport.push_input(e,true);await process_frame
	e=InputEventKey.new();e.keycode=k;viewport.push_input(e,true);await process_frame
func wheel(pos:Vector2,direction:MouseButton)->void:
	var e:=InputEventMouseButton.new();e.button_index=direction;e.position=pos;e.global_position=pos;e.pressed=true
	root.push_input(e,true);await frames(3)
func card(index:int)->bool:
	var b:Button=nav.hub.cards[index]
	var rect:Rect2=nav.hub.scroll.get_global_rect()
	for i in 20:
		if rect.has_point(b.get_global_rect().get_center()):break
		await wheel(rect.get_center(),MOUSE_BUTTON_WHEEL_DOWN if b.get_global_rect().get_center().y>rect.end.y else MOUSE_BUTTON_WHEEL_UP)
	if not rect.has_point(b.get_global_rect().get_center()):return false
	await click(b)
	return true
func native_mouse(control:Control)->void:
	var scale:=Vector2(DisplayServer.window_get_size())/root.get_visible_rect().size
	var global:=Vector2(DisplayServer.window_get_position())+control.get_global_rect().get_center()*scale
	var result:=OS.execute("xdotool",["mousemove",str(roundi(global.x)),str(roundi(global.y)),"click","1"])
	print("NATIVE X11 click ",control.name," point=",global," status=",result)
	await frames(4)
func native_key(symbol:String)->void:
	var result:=OS.execute("xdotool",["key",symbol])
	if result!=0:print("NATIVE X11 key error ",symbol," status=",result)
	await frames(3)
func pick(button:OptionButton,index:int)->bool:
	if button.selected==index:return true
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	await native_mouse(button)
	var pop:=button.get_popup()
	print("NATIVE POPUP open=",pop.visible," target=",index," selected=",button.selected," focused=",pop.get_focused_item()," window=",pop.position," size=",pop.size)
	if not pop.visible:
		RenderingServer.render_loop_enabled=false
		return false
	for i in button.item_count+2:
		if pop.get_focused_item()==index:break
		await native_key("Down")
	print("NATIVE POPUP before accept focused=",pop.get_focused_item()," target=",index)
	if pop.get_focused_item()==index:await native_key("Return")
	await process_frame
	await RenderingServer.frame_post_draw
	var selected_ok:=button.selected==index and not pop.visible
	if not selected_ok:
		var screen:=DisplayServer.screen_get_image(DisplayServer.window_get_current_screen())
		if is_instance_valid(screen) and not screen.is_empty():screen.save_png(output.path_join("popup-failure-"+str(index)+".png"))
	print("NATIVE POPUP selected=",button.selected," target=",index," visible=",pop.visible)
	RenderingServer.render_loop_enabled=false
	return selected_ok
func slider(s:HSlider,f:float)->void:
	var r:=s.get_global_rect()
	await click_at(Vector2(lerpf(r.position.x+5.,r.end.x-5.,clampf(f,0.,1.)),r.get_center().y))
func snap(label:String)->bool:
	RenderingServer.render_loop_enabled=true
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	var result:=im.save_png(output.path_join(label+".png"))
	RenderingServer.render_loop_enabled=false
	return result==OK and im.get_width()>=960 and im.get_height()>=540
func wait_stage(target:int)->Node3D:
	for i in 500:
		await process_frame
		var g:=current_scene
		if is_instance_valid(g) and g.has_method("explore_stage_index") and int(g.call("explore_stage_index"))==target and g.get("state")=="READY" and is_instance_valid(g.get("exploration_panel")) and g.exploration_panel.visible:return g
	return null
func map_click(p:FreeExplorePanel,q:Vector2)->void:
	var r:=p.map.image_rect
	var uv:Vector2=(q-p.map.view_bounds.position)/p.map.view_bounds.size
	await click_at(p.map.global_position+r.position+uv*r.size)
func choose_safe(p:FreeExplorePanel,world:Node3D,original:Vector3,spec:Dictionary)->Array[Vector2]:
	var b:=p.map.full_bounds
	var candidates:Array[Vector2]=[]
	for z in [.72,.24,.52,.86,.37,.14,.67]:
		for x in [.64,.32,.82,.16,.51,.73]:
			var q:=b.position+b.size*Vector2(x,z)
			if q.distance_to(Vector2(original.x,original.z))>minf(150.,b.size.length()*.18) and FreeExplorePlacement.unsafe(world,q,spec).is_empty():candidates.append(q)
	return candidates
func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--gui-stage="):stage=clampi(a.trim_prefix("--gui-stage=").to_int(),0,5)
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
	if not check(DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="gl_compatibility" and WorldPreviewProfile.active() and not output.is_empty(),"actual native Compatibility GUI + full v0.4 world profile"):stop();return
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled=false
	var profile:=CareerProgress.new()
	if not check(not FileAccess.file_exists(CareerProgress.SAVE_PATH) and profile.save_profile()==OK,"isolated seeded career save"):stop();return
	var before:=FileAccess.get_sha256(CareerProgress.SAVE_PATH)
	change_scene_to_file("res://scenes/tire_lab.tscn");await scene_changed;await ticks(3)
	nav=root.get_node("ModeNavigation");await frames(3)
	if not check(nav.main_menu_button.is_visible_in_tree(),"actual Main Menu button available"):stop();return
	await click(nav.main_menu_button);await frames(3)
	var opened:bool=nav.hub.visible
	var chose_explore:bool=false
	if opened:chose_explore=await card(11)
	if not check(opened and chose_explore,"actual mouse Main Menu then visible Free Exploration card"):stop();return
	var g:=await wait_stage(0)
	if not check(is_instance_valid(g),"actual mode opens Irish atlas, no stage metadata injection"):stop();return
	if stage!=0:
		var first:FreeExplorePanel=g.exploration_panel
		var picked_stage:=await pick(first.stage_picker,stage)
		if not check(picked_stage and not first.stage_button.disabled,"actual popup keyboard selection of requested mountain"):stop();return
		await click(first.stage_button)
		g=await wait_stage(stage)
		if not check(is_instance_valid(g),"actual Load Mountain click opens requested atlas"):stop();return
	await ticks(3)
	var panel:FreeExplorePanel=g.exploration_panel
	var world:Node3D=g.world
	if not check(g.career.exploring() and g.career.read_only and panel.visible and panel.map.map_texture!=null and panel.tire_picker.item_count==15 and panel.stage_picker.item_count==6,"requested real mountain read-only with all tire choices"):stop();return
	if not check(await snap("01-atlas"),"actual native atlas frame"):stop();return
	var original:Vector3=g.tire.position
	if not check(await pick(panel.tire_picker,CareerProgress.TIRE_IDS.find("mini_car")),"actual tire popup selects mini car"):stop();return
	var b:=panel.map.full_bounds
	# Left edge is inside the rendered map but outside the tire safety margin.
	await map_click(panel,b.position+Vector2(b.size.x*.000001,b.size.y*.5))
	if not check(panel.confirm_button.disabled and "edge" in panel.status.text.to_lower() and original.distance_to(g.tire.position)<.01,"actual edge map click rejects unsafe tire placement"):stop();return
	await click(panel.confirm_button)
	if not check(panel.visible and original.distance_to(g.tire.position)<.01,"disabled Confirm cannot move the actual tire"):stop();return
	var spec:=CareerTireArt.lookup("mini_car")
	var candidates:=choose_safe(panel,world,original,spec)
	var placed:=false
	var chosen:=Vector2.ZERO
	for q in candidates.slice(0,8):
		await map_click(panel,q)
		if panel.confirm_button.disabled:continue
		chosen=panel.map.selected
		if chosen.distance_to(q)>maxf(.05,b.size.length()*.00001):continue
		await click(panel.confirm_button)
		for i in 90:
			await physics_frame
			if not panel.busy:break
		if not panel.visible and g.career.selected_id=="mini_car":
			placed=true;break
		print("ACTUAL GUI PLACEMENT REJECT stage=",stage," requested=",q," reason=",panel.status.text)
	if not check(placed,"actual map click and Confirm find resident physical clearance"):stop();return
	var seated:Vector3=g.tire.position
	if not check(Vector2(seated.x,seated.z).distance_to(chosen)<.05 and seated.distance_to(original)>minf(100.,b.size.length()*.1) and g.tire.freeze,"real distant tire seat confirmed, still unlaunched"):stop();return
	print("GUI SEAT stage=",stage," original=",original," confirmed=",seated," bounds=",b)
	if not check(await snap("02-ready"),"actual native relocated ready frame"):stop();return
	await key(KEY_F7)
	if not check(panel.visible,"actual F7 reopens atlas before launch"):stop();return
	# A fresh frame updates map rectangle after reopening; no move until confirmation.
	if not check(await snap("03-reopened"),"actual reopened atlas frame"):stop();return
	await map_click(panel,b.position+b.size*Vector2(.01,.01))
	await click(panel.cancel_button)
	if not check(not panel.visible and seated.distance_to(g.tire.position)<.1,"actual Cancel preserves confirmed position"):stop();return
	var aim_slider:HSlider
	var power_slider:HSlider
	var launch_button:Button
	if stage<4:
		aim_slider=g.aim_slider;power_slider=g.power_slider;launch_button=g.launch_button
	elif stage==4:
		aim_slider=g.exploration_launch_panel.aim_slider;power_slider=g.exploration_launch_panel.power_slider;launch_button=g.exploration_launch_panel.launch_button
	else:
		aim_slider=g.aim_slider;power_slider=g.power_slider;launch_button=g.launch_button
	if not check(aim_slider.is_visible_in_tree() and aim_slider.max_value-aim_slider.min_value>=359. and launch_button.is_visible_in_tree(),"actual full-circle heading and launch controls"):stop();return
	await slider(aim_slider,.12)
	var first_heading:float=g.aim if stage<4 else deg_to_rad(g.heading)
	await slider(aim_slider,.62)
	var second_heading:float=g.aim if stage<4 else deg_to_rad(g.heading)
	if not check(absf(wrapf(second_heading-first_heading,-PI,PI))>2.6,"two actual heading slider clicks select opposite directions"):stop();return
	var normal:Vector3=world.normal_at(seated.x,seated.z)
	var toward:=Vector2(normal.x,normal.z).normalized()
	if toward.length_squared()<.2:toward=Vector2.RIGHT
	var yaw:=atan2(toward.y,toward.x)
	var desired:=rad_to_deg(yaw) if stage<4 and aim_slider.min_value<0. else fposmod(rad_to_deg(yaw)+90.,360.)
	await slider(aim_slider,(desired-aim_slider.min_value)/(aim_slider.max_value-aim_slider.min_value))
	await slider(power_slider,.55)
	var actual_yaw:float=g.aim if stage<4 else deg_to_rad(g.heading-90.)
	var release_reason:=FreeExplorePlacement.release_safe(g,world,Vector2(seated.x,seated.z),spec,actual_yaw)
	if not check(release_reason.is_empty(),"actual selected heading has genuine physical clearance"):stop();return
	await click(launch_button)
	if not check(g.state=="RUNNING" and not g.tire.freeze,"actual visible Launch releases real relocated tire"):stop();return
	var initial_position:Vector3=g.tire.position
	await key(KEY_F7)
	if not check(not panel.visible and g.state=="RUNNING","actual mid-run F7 cannot open relocation map"):stop();return
	await ticks(90)
	var final_position:Vector3=g.tire.position
	if not check(final_position.distance_to(initial_position)>.15,"actual physical trajectory advances from chosen seat"):stop();return
	print("GUI LAUNCH stage=",stage," heading_east_rad=",actual_yaw," initial=",initial_position," final=",final_position," velocity=",g.tire.linear_velocity," state=",g.state)
	if not check(await snap("04-rolling"),"actual native rolling frame"):stop();return
	await click(nav.main_menu_button);await frames(3)
	var hub_open:bool=nav.hub.visible
	var chose_descent:bool=false
	if hub_open:chose_descent=await card(0)
	if not check(hub_open and chose_descent,"actual Main Menu and visible Descent card leave exploration"):stop();return
	for i in 500:
		await process_frame
		if is_instance_valid(current_scene) and current_scene!=g and current_scene.scene_file_path in ["res://scenes/descent.tscn","res://scenes/descent_next_gen.tscn"]:break
	var ordinary:=current_scene
	if not check(is_instance_valid(ordinary) and ordinary!=g and not bool(ordinary.get("exploration_mode")) and not ordinary.career.exploring(),"actual normal career restored; unrestricted runtime did not leak"):stop();return
	check(FileAccess.get_sha256(CareerProgress.SAVE_PATH)==before,"seeded normal career save bytes unchanged")
	stop()
