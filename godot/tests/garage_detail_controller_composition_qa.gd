extends SceneTree
## Actual real garage Control with actual authoritative runtime; isolated
## read-only fixture, no terrain world or fake UI. Native run optionally
## captures actual showroom frames, headless verifies real pointer/keyboard.
## Composition fixture owns the actual current SceneTree modal so the central
## adapter executes the same production context path.
const Runtime=preload("res://scripts/career_runtime.gd")
const P=Runtime.Progress
class FixtureGame extends Node3D:
	var career:=Runtime.new()
	var career_panel:Control
	func _unhandled_input(e:InputEvent)->void:
		# Exact existing production modal close adapter (descent.gd).
		if is_instance_valid(career_panel) and career_panel.visible:
			if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_G,KEY_F8,KEY_ESCAPE]:career_panel.hide()
			get_viewport().set_input_as_handled()
	var state:="READY"
	var shots:=5
	const MAX_SHOTS:=5
	var biome:=0
	var livery_calls:=0
	var fitting_calls:=0
	func _select_tire(i:int)->void:career.select(i)
	func _career_set_stage(s:int,m:int)->bool:biome=s;return career.set_mode(m)
	func _apply_career_livery()->void:livery_calls+=1
	func _apply_career_fitting()->void:fitting_calls+=1
var checks:=0
var failures:=0
var capture_dir:=""
var garage:Control
var g:FixtureGame
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func settle(n:=4)->void:
	for i in n:await process_frame
func reveal(c:Control)->void:
	var n:=c.get_parent()
	while is_instance_valid(n):
		if n is ScrollContainer:n.ensure_control_visible(c);await settle(5)
		n=n.get_parent()
func click(c:Control)->void:
	await reveal(c)
	var rect:=c.get_global_rect().intersection(Rect2(Vector2.ZERO,Vector2(root.content_scale_size)))
	if rect.size.x<=1 or rect.size.y<=1:print("CLICK OUT OF BOUNDS ",c.get_path()," ",rect);return
	var p:=rect.get_center();var m:=InputEventMouseMotion.new();m.position=p;m.global_position=p;root.push_input(m,true);await process_frame
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;e.pressed=pressed;root.push_input(e,true);await process_frame
func key(code:Key)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;root.push_input(e,true);await process_frame
func joy_edge(code:JoyButton,pressed:bool,device:=0)->void:
	var e:=InputEventJoypadButton.new();e.device=device;e.button_index=code;e.pressed=pressed;e.pressure=1. if pressed else 0.;root.push_input(e,true);await process_frame
func joy(code:JoyButton)->void:
	await joy_edge(code,true);await joy_edge(code,false)
func ratio(c:Control)->float:
	var rect:=c.get_global_rect()
	return rect.intersection(Rect2(Vector2.ZERO,Vector2(root.content_scale_size))).get_area()/maxf(1.,rect.get_area())
func back_button(node:Node)->Button:
	if node is Button and node.text=="RETURN  [Esc]":return node
	for child in node.get_children():
		var found:=back_button(child)
		if found:return found
	return null
func run()->void:
	var dim:=Vector2i(1280,720)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dimensions="):
			var parts:=arg.trim_prefix("--dimensions=").split("x");dim=Vector2i(int(parts[0]),int(parts[1]))
	root.size=dim;root.content_scale_size=dim
	g=FixtureGame.new();g.scene_file_path="res://scenes/descent_next_gen.tscn";g.career.setup(true);root.add_child(g);current_scene=g
	var layer:=CanvasLayer.new();g.add_child(layer);garage=load("res://scripts/career_garage.gd").new();garage.game=g;g.career_panel=garage;layer.add_child(garage);garage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);garage.toggle();await settle(12)
	var original:Dictionary=g.career.spec().duplicate(true)
	var nav:=root.get_node("ModeNavigation");var central:bool=is_instance_valid(nav.controller_menu)
	check(central==("--controller-menu-review" in OS.get_cmdline_user_args() and not "--no-controller-menu-review" in OS.get_cmdline_user_args()),"central runtime optional flag exact")
	check(garage.detail_view_review==(not "--no-garage-detail-view-review" in OS.get_cmdline_user_args()),"control available on normal startup, hidden only by explicit negative")
	var initial:bool=garage.detail_view_review
	check(garage.detail_view_active==false,"initial True Scale")
	if not initial:
		check(not is_instance_valid(garage.true_scale_button) and not is_instance_valid(garage.detail_view_button),"explicit negative hides review controls")
		check(not garage.hero_size.text.contains("NOT SCALE COMPARABLE"),"no hidden detail indicator")
		print("GARAGE DETAIL CONTROLLER COMPOSITION QA %d assertions, %d failures"%[checks,failures]);quit(1 if failures>0 else 0);return
	var a:Button=garage.true_scale_button;var b:Button=garage.detail_view_button
	var a_count:=[0];var b_count:=[0]
	a.pressed.connect(func():a_count[0]+=1);b.pressed.connect(func():b_count[0]+=1)
	for control in [a,b]:
		check(control.gui_input.is_connected(garage._detail_controller_input.bind(control))!=central,"local Joy-A handler connection only when central absent")
		check(control.focus_exited.is_connected(garage._cancel_detail_controller.bind(control))!=central,"local arm-cancel handler connection only when central absent")
	check(a.is_visible_in_tree() and b.is_visible_in_tree() and ratio(a)>.99 and ratio(b)>.99,"both real mode controls entirely visible")
	var hero:Control=garage.hero_studio if is_instance_valid(garage.hero_studio) else garage.hero_image
	print("DETAIL_UI_GEOMETRY ",JSON.stringify({"canvas":[dim.x,dim.y],"inner":[hero.size.x,hero.size.y],"row":[garage.view_mode_row.size.x,garage.view_mode_row.size.y],"true_visible":ratio(a),"detail_visible":ratio(b)}))
	garage.preview_tabs[0].grab_focus();await key(KEY_UP);await settle(2)
	check(a.has_focus(),"actual keyboard from Style tab enters True Scale control")
	await joy(JOY_BUTTON_DPAD_RIGHT);await settle(2);check(b.has_focus(),"actual controller D-pad enters Detail control")
	await joy(JOY_BUTTON_A);await settle(3);check(garage.detail_view_active and b.has_focus(),"actual controller A activates focused Detail")
	check(b_count[0]==int(central) and a_count[0]==0,"exactly one central Detail pressed signal or independent local fallback, never duplicate")
	await joy(JOY_BUTTON_DPAD_LEFT);await settle(2);check(a.has_focus(),"actual controller D-pad returns to True Scale control")
	await joy(JOY_BUTTON_A);await settle(3);check(not garage.detail_view_active and a.has_focus(),"actual controller A restores True Scale")
	check(a_count[0]==int(central) and b_count[0]==int(central),"exactly one central True Scale pressed signal or independent local fallback")
	await joy(JOY_BUTTON_DPAD_RIGHT);await joy_edge(JOY_BUTTON_A,true);await settle(2)
	check(not garage.detail_view_active,"held controller A does not alter inspection until release")
	await joy(JOY_BUTTON_DPAD_LEFT);await joy_edge(JOY_BUTTON_A,false);await settle(2)
	check(not garage.detail_view_active and a.has_focus(),"held A canceled when focus changes before release")
	await joy(JOY_BUTTON_DPAD_RIGHT);await joy_edge(JOY_BUTTON_A,true)
	nav.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT);garage.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT);await joy_edge(JOY_BUTTON_A,false);await settle(2)
	check(not garage.detail_view_active,"simulated engine window-focus notification clears armed controller input")
	if central:
		await joy_edge(JOY_BUTTON_A,true);nav.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT);garage.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
		var count:int=b_count[0];await joy(JOY_BUTTON_A);await settle(2)
		check(garage.detail_view_active and b_count[0]==count+1,"fresh deliberate Detail after lost release activates exactly once centrally")
		a.grab_focus();await joy(JOY_BUTTON_A);b.grab_focus();await settle(2)
		await joy_edge(JOY_BUTTON_A,true);Input.joy_connection_changed.emit(0,false);Input.joy_connection_changed.emit(0,true)
		count=b_count[0];await joy_edge(JOY_BUTTON_A,false);await settle(2)
		check(not garage.detail_view_active and b_count[0]==count,"stale disconnected release cannot centrally activate Detail")
	await joy_edge(JOY_BUTTON_A,true);await key(KEY_ESCAPE);await settle(2)
	check(not garage.visible and not garage.detail_view_active,"Escape hides current modal while controller held")
	garage.toggle();await settle(3);b.grab_focus();await joy_edge(JOY_BUTTON_A,false);await settle(2)
	check(garage.visible and not garage.detail_view_active,"release after modal close/reopen cannot trigger Detail")
	await joy(JOY_BUTTON_A);await settle(2);check(garage.detail_view_active,"fresh focused controller press/release works after cancel")
	await joy(JOY_BUTTON_DPAD_LEFT);await joy(JOY_BUTTON_A);await settle(2)
	await click(b);await settle(5)
	check(garage.detail_view_active and garage.hero_size.text.contains("DETAIL VIEW / NOT SCALE COMPARABLE"),"actual pointer opens explicitly labeled Detail View")
	await click(garage.livery_buttons[2]);await settle(4)
	await click(garage.preview_tabs[1]);await click(garage.fitting_buttons[2]);await settle(4)
	check(garage.detail_view_active and garage.preview_design==2 and garage.fitting_preview==2 and garage.fitting_apply.disabled,"independent locked cosmetic/fitting previews remain separate in Detail")
	check(g.career.spec()==original and g.career.fitting_preference_for()==0 and g.career.livery_for()==0,"no profile, physical specification or equipped preview change")
	a.grab_focus();await key(KEY_ENTER);await settle(4)
	check(a.has_focus() and not garage.detail_view_active and garage.hero_size.text.contains("TRUE SCALE / FIXED EYE"),"actual focused keyboard True Scale restores explicit indication")
	await click(b);await click(garage.rows[1]);await settle(4)
	check(garage.inspected==1 and not garage.detail_view_active and g.career.selected_id=="child_bike","another actual tire inspection resets True Scale without locked equip")
	await click(b);var back:=back_button(garage);await click(back);await settle(4)
	check(not garage.visible and not garage.detail_view_active,"actual Return button closes and resets Detail")
	garage.toggle();await settle(4);check(garage.visible and not garage.detail_view_active,"actual reopen remains True Scale")
	await click(b);await key(KEY_ESCAPE);await settle(4)
	check(not garage.visible and not garage.detail_view_active,"Escape through unchanged production close adapter resets Detail")
	garage.toggle();await settle(4);check(garage.visible and not garage.detail_view_active,"reopen following Escape remains True Scale")
	print("GARAGE DETAIL CONTROLLER COMPOSITION QA %d assertions, %d failures"%[checks,failures]);quit(1 if failures>0 else 0)
