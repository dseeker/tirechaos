extends SceneTree
# Actual production Golf and Curling scene + persistent nav/settings.
var checks:=0
var bad:=0
var game:Node
var nav:Node
var settings:Node
var audit_only:=false
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func frames(n:=6)->void:
	for i in n:await process_frame
func mouse(p:Vector2,pressed:bool)->void:
	var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;e.pressed=pressed;root.push_input(e,true);await frames(2)
func motion(p:Vector2)->void:
	var m:=InputEventMouseMotion.new();m.position=p;m.global_position=p;root.push_input(m,true);await frames(2)
func push_key(code:Key,pressed:bool)->void:
	var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;root.push_input(e,true);await frames(2)
func key(code:Key)->void:
	for pressed in [true,false]:await push_key(code,pressed)
func snapshot(tag:String)->void:
	var h:GolfTimingHUD=game.timing_hud
	print("NAV_INPUT_PROBE ",JSON.stringify({"tag":tag,"mode":game.scene_file_path,"paused":paused,"hub":nav.hub.visible,"pause":nav.pause_panel.visible,"settings":settings.panel.visible if is_instance_valid(settings.panel) else false,"shot":game.shot,"state":game.state,"charging":h.charging,"charge_elapsed":h.charge_elapsed,"power":game.power,"popup":game.choice.picker.get_popup().visible,"camera":game.camera_choice}))
func open_mode(path:String)->void:
	if is_instance_valid(game):root.remove_child(game);game.queue_free();await frames(2)
	game=load(path).instantiate();root.add_child(game);current_scene=game;await frames(8)
func charge_probe(which:Key,tag:String)->void:
	var h:GolfTimingHUD=game.timing_hud;var r:=h.charge_button.get_global_rect();var p:=r.get_center()
	await motion(p);await mouse(p,true)
	check(h.charging and game.state==0 and game.shot==0,tag+" actual pointer hold starts uncommitted charge")
	for i in 48:await physics_frame
	var retained_power:float=game.power;var retained_aim:float=game.aim;var retained_offset:float=game.offset
	snapshot(tag+"-held")
	await key(which)
	snapshot(tag+"-opened")
	if not audit_only:check(paused and game.shot==0 and game.state==0 and not h.charging and h.charge_elapsed==0.,tag+" modal opening cancels charge before physical release")
	await mouse(p,false)
	snapshot(tag+"-released-behind-modal")
	await key(KEY_ESCAPE)
	await frames(5);snapshot(tag+"-resumed")
	check(not paused and not nav.menu_open and not settings.panel.visible and game.shot==0 and game.state==0,tag+" interruption and release never launch")
	check(not h.charging,tag+" release behind modal must not leave stuck charge")
	if audit_only:return
	check(game.power==retained_power and game.aim==retained_aim and game.offset==retained_offset and game.power==h.power_value,tag+" cancelled charge retains exact displayed settings")
	if which==KEY_F12:
		var manual:=h.set_button.get_global_rect().get_center()
		await motion(manual);await mouse(manual,true);await mouse(manual,false)
	else:
		await motion(p);await mouse(p,true)
		check(h.charging and game.shot==0,tag+" fresh physical hold starts normally")
		for i in 48:await physics_frame
		check(game.shot==0 and h.charging,tag+" new charge only launches after explicit release")
		await mouse(p,false)
	check(game.state==1 and game.shot==1 and not h.charging,tag+" explicit fresh release/manual button launches exactly once")
	var tire:RigidBody3D=game.active_tire if game is TireTrials else game.tire
	check(is_instance_valid(tire) and tire.linear_velocity.length()>0.0,tag+" actual physical launched body")
	await key(KEY_ESCAPE);check(paused and nav.pause_panel.visible,tag+" real running shot opens pause")
	var pos:=tire.position;var vel:=tire.linear_velocity;var old_camera:int=game.camera_choice
	await key(KEY_C);await frames(6)
	check(game.shot==1 and game.state==1 and tire.position==pos and tire.linear_velocity==vel and game.camera_choice==old_camera,tag+" paused running physics/score/camera remain unchanged")
	await key(KEY_ESCAPE);await key(KEY_C);await frames(3)
	check(not paused and game.shot==1 and game.state==1 and game.camera_choice==(old_camera+1)%3,tag+" resume preserves run and live C cycles actual camera")
func drag_probe(control:Control,tag:String)->void:
	var h:GolfTimingHUD=game.timing_hud;var r:=control.get_global_rect()
	var p:=r.position+Vector2(r.size.x*.70,r.size.y*.30)
	await motion(p);await mouse(p,true)
	check(bool(control.get("dragging")),tag+" starts actual pointer drag")
	var power_before:float=game.power;var aim_before:float=game.aim
	await key(KEY_F8);check(paused and not bool(control.get("dragging")),tag+" menu interruption cancels actual drag")
	await mouse(p,false);await key(KEY_ESCAPE);await motion(r.position+Vector2(r.size.x*.20,r.size.y*.40))
	check(not paused and not bool(control.get("dragging")) and game.power==power_before and game.aim==aim_before and game.shot==0,tag+" unheld mouse movement after resume cannot alter launch input")
func keyboard_focus_probe()->void:
	var h:GolfTimingHUD=game.timing_hud
	h.charge_button.grab_focus();await push_key(KEY_ENTER,true);await frames(24)
	check(h.charging and h.charge_button.has_focus() and game.shot==0,"actual focused keyboard hold starts charge")
	snapshot("keyboard-held")
	var p:Vector2=nav.main_menu_button.get_global_rect().get_center()
	await motion(p);var before:float=game.power;await mouse(p,true)
	snapshot("keyboard-menu-mouse-down")
	check(not h.charging and game.shot==0 and not paused and game.power==before,"actual mouse focus change cancels keyboard hold even before tree pause")
	await mouse(p,false);check(nav.hub.visible and paused and game.shot==0,"actual clicked Main Menu opens without launching")
	await push_key(KEY_ENTER,false);await key(KEY_ESCAPE);await frames(3)
	check(not paused and not h.charging and game.shot==0,"actual keyboard release behind hub and return do not launch")
	snapshot("keyboard-resumed")
	h.charge_button.grab_focus();await push_key(KEY_ENTER,true);await frames(20)
	check(h.charging and game.shot==0,"actual new keyboard hold starts after menu interruption")
	await key(KEY_TAB);check(not h.charging and game.shot==0 and not h.charge_button.has_focus(),"actual Tab focus navigation cancels uncommitted held charge")
	await push_key(KEY_ENTER,false);check(game.shot==0 and game.state==0,"physical release after Tab never launches")
	h.charge_button.grab_focus();await push_key(KEY_ENTER,true);await frames(24)
	check(h.charging and game.shot==0,"actual fresh keyboard hold remains uncommitted until release")
	await push_key(KEY_ENTER,false);check(not h.charging and game.shot==1 and game.state==1 and is_instance_valid(game.tire) and game.tire.linear_velocity.length()>0.,"normal focused keyboard release launches exactly one genuine body")
	snapshot("keyboard-deliberate-release")
func popup_probe()->void:
	var c:OptionButton=game.choice.picker;c.grab_focus();await key(KEY_ENTER);await frames(4)
	check(c.get_popup().visible,"actual standalone tire selector dropdown open")
	snapshot("popup-open")
	await key(KEY_ESCAPE);await frames(4)
	snapshot("popup-esc")
	check(not c.get_popup().visible and not nav.menu_open and not paused,"first Esc closes only dropdown, not global pause")
	if nav.menu_open:nav.resume()
	if c.get_popup().visible:c.get_popup().hide()
func run()->void:
	root.size=Vector2i(1280,720);root.content_scale_size=root.size
	audit_only="--audit-original" in OS.get_cmdline_user_args()
	nav=root.get_node("ModeNavigation");settings=root.get_node("PlayerSettings")
	await open_mode("res://scenes/tire_curling.tscn");await popup_probe()
	if not audit_only:
		await drag_probe(game.timing_hud.aim_dial,"aim-dial drag")
		await drag_probe(game.timing_hud.power_meter,"power-meter drag")
	await open_mode("res://scenes/tire_curling.tscn");await charge_probe(KEY_F8,"hub")
	await open_mode("res://scenes/tire_golf.tscn");await charge_probe(KEY_ESCAPE,"pause")
	await open_mode("res://scenes/tire_golf.tscn");await charge_probe(KEY_F12,"settings")
	if not audit_only:
		await open_mode("res://scenes/tire_golf.tscn");await keyboard_focus_probe()
	print("NAV INPUT INTERRUPTION %d assertions, %d failures"%[checks,bad]);quit(1 if bad>0 else 0)
