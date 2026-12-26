extends SceneTree
## Standalone actual Control input dispatch, no 3D world or scoring fixtures.
const HUD=preload("res://scripts/golf_timing_hud.gd")
var widget:HUD
var checks:=0
var failures:=0
var launches:=0
var aims:Array[float]=[]
var powers:Array[float]=[]
var offsets:Array[float]=[]
var output:=""
func _initialize()->void:call_deferred("run")
func check(ok:bool,what:String)->void:
	checks+=1;print(("PASS " if ok else "FAIL ")+what)
	if not ok:failures+=1
func frames(n:int)->void:
	for i in n:await process_frame
func move(at:Vector2)->void:
	var e:=InputEventMouseMotion.new();e.position=at;e.global_position=at;root.push_input(e,true);await process_frame
func mouse(at:Vector2,pressed:bool)->void:
	var e:=InputEventMouseButton.new();e.position=at;e.global_position=at;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;e.pressed=pressed;root.push_input(e,true);await process_frame
func click(at:Vector2)->void:
	await move(at);await mouse(at,true);await mouse(at,false)
func key(code:Key)->void:
	for down in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down;root.push_input(e,true);await process_frame
func snap(name:String)->void:
	if output.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();print("GOLF_UI_FRAME ",name," size=",image.get_size()," save=",image.save_png(output.path_join(name+".png")))
func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):output=arg.trim_prefix("--capture-dir=")
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output)
	root.size=Vector2i(1280,720)
	var bg:=ColorRect.new();bg.color=Color("#233241");bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);bg.mouse_filter=Control.MOUSE_FILTER_IGNORE;root.add_child(bg)
	widget=HUD.new();widget.configure(-12.,12.,3.,14.,-2.1,2.1);widget.position=Vector2(340,505);widget.size=Vector2(600,152);root.add_child(widget)
	widget.angle_changed.connect(func(v:float):aims.append(v);widget.sync_values(v,widget.power_value,widget.offset_value))
	widget.power_changed.connect(func(v:float):powers.append(v);widget.sync_values(widget.angle_value,v,widget.offset_value))
	widget.offset_changed.connect(func(v:float):offsets.append(v);widget.sync_values(widget.angle_value,widget.power_value,v))
	widget.launch_requested.connect(func():launches+=1;print("UI_LAUNCH_REQUEST ",launches," power=",widget.power_value," aim=",widget.angle_value," offset=",widget.offset_value))
	await frames(6)
	check(widget.angle_value==0. and widget.power_value==3. and widget.offset_value==0.,"neutral aim and minimum power; no pre-solved shot")
	check(launches==0 and aims.is_empty() and powers.is_empty(),"configuration emits no input or launch")
	check(widget.size.x>=495. and widget.aim_dial.get_global_rect().size.x>100. and widget.power_meter.get_global_rect().size.x>100.,"actual laid-out aim arc and segmented meter")
	await snap("01-neutral-ready")
	var dial:=widget.aim_dial.get_global_rect();var aim_point:=dial.position+Vector2(dial.size.x*.72,dial.size.y*.32)
	await click(aim_point)
	check(not aims.is_empty() and widget.angle_value>0. and widget.angle_value<=12.,"actual mouse click selects a non-neutral aim angle")
	var previous_angle:=widget.angle_value;widget.aim_dial.grab_focus();await key(KEY_LEFT)
	check(widget.angle_value<previous_angle,"focused aim dial accessible by left arrow")
	await click(widget.offset_plus.get_global_rect().get_center())
	check(not offsets.is_empty() and is_equal_approx(widget.offset_value,.05),"actual lateral placement plus button")
	var meter:=widget.power_meter.get_global_rect();await click(meter.position+Vector2(meter.size.x*.55,meter.size.y*.40))
	check(not powers.is_empty() and widget.power_value>3. and widget.power_value<14.,"actual segmented power gauge manual click")
	var manual_power:=widget.power_value;widget.power_meter.grab_focus();await key(KEY_RIGHT)
	check(widget.power_value>manual_power,"focused exact power adjustment accessible by keyboard")
	await snap("02-manual-targeting")
	var button:=widget.charge_button.get_global_rect().get_center();await move(button);await mouse(button,true)
	check(widget.charging and widget.power_value<=3.25 and launches==0,"actual hold starts at minimum without launching")
	# Fixed 60Hz native/headless frame advancement from command line; the
	# same process callback updates the real visible bar as a normal game.
	await frames(43)
	check(widget.charging and widget.power_value>3. and widget.power_value<14. and launches==0,"duration changes actual meter value, never auto-releases")
	await snap("03-charge-in-progress")
	widget.configure(-12.,12.,3.,14.,-2.1,2.1);widget.set_launch_enabled(true)
	check(widget.charging,"repeat configure/sync/enable during a hold is idempotent")
	await frames(63)
	check(widget.charging and launches==0,"holding past maximum rebounds instead of automatic perfect shot")
	await mouse(button,false)
	check(not widget.charging and launches==1,"one explicit mouse release requests exactly one launch")
	await mouse(button,false);check(launches==1,"duplicate release does not launch again")
	await move(button);await mouse(button,true);await frames(8)
	widget.set_launch_enabled(false);await mouse(button,false)
	check(not widget.charging and launches==1,"disable during hold safely cancels and cannot release")
	check(widget.charge_button.disabled and widget.set_button.disabled,"actual buttons disabled during active game")
	var frozen:=widget.angle_value;await click(aim_point)
	check(widget.angle_value==frozen,"disabled aim cannot change")
	widget.set_launch_enabled(true)
	widget.sync_values(-4.5,6.25,-.6);var counts:=Vector3i(aims.size(),powers.size(),offsets.size());widget.sync_values(-4.5,6.25,-.6)
	check(counts==Vector3i(aims.size(),powers.size(),offsets.size()) and widget.power_value==6.25,"external backing slider sync cannot recurse or emit")
	await click(widget.set_button.get_global_rect().get_center())
	check(launches==2 and widget.power_value==6.25,"accessible manual launch uses explicit exact set power")
	widget.set_button.grab_focus();await key(KEY_ENTER)
	check(launches==3,"focused manual launch accepts keyboard Enter once")
	await move(button);await mouse(button,true);widget.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT);await mouse(button,false)
	check(launches==3 and not widget.charging,"window focus loss cancels a held shot safely")
	widget.configure(-30.,30.,1.,9.,0.,0.,false);widget.sync_values(-8.,1.,0.)
	check(not widget.offset_row.visible and widget.power_value==1. and widget.angle_value==-8.,"alternate minigame ranges including hidden offset work")
	widget.size=Vector2(495,144);widget.position=Vector2(0,0);await frames(5)
	var compact_bounds:=widget.get_global_rect()
	print("COMPACT_LAYOUT ",compact_bounds," aim=",widget.aim_dial.get_global_rect()," power=",widget.power_meter.get_global_rect()," charge=",widget.charge_button.get_global_rect()," set=",widget.set_button.get_global_rect())
	check(absf(widget.size.x-495.)<=1. and widget.aim_dial.get_global_rect().size.x>=145. and compact_bounds.grow(1.).encloses(widget.aim_dial.get_global_rect()) and compact_bounds.grow(1.).encloses(widget.power_meter.get_global_rect()) and compact_bounds.grow(1.).encloses(widget.charge_button.get_global_rect()) and compact_bounds.grow(1.).encloses(widget.set_button.get_global_rect()),"compact 495px layout keeps interactive controls in bounds")
	var previous_launches:=launches
	await click(widget.power_meter.get_global_rect().get_center())
	check(widget.power_value>1. and launches==previous_launches,"compact actual manual power input never auto-releases")
	await click(widget.set_button.get_global_rect().get_center())
	check(launches==previous_launches+1,"compact actual manual launch remains reachable and emits exactly one action")
	await snap("04-compact-no-offset")
	widget.configure(-180.,180.,1.,9.,0.,0.,false);widget.sync_values(0.,1.,0.)
	await frames(5)
	var circle:=widget.aim_dial.get_global_rect()
	await click(circle.get_center()+Vector2(-30.,0.))
	check(widget.aim_dial.full_circle and absf(widget.angle_value+90.)<1.,"actual golf compass can select perpendicular left recovery")
	await click(circle.get_center()+Vector2(24.,24.))
	check(absf(widget.angle_value-135.)<1. and launches==previous_launches+1,"actual golf compass selects backward-right aim without auto launch")
	print("GOLF_TIMING_HUD_QA checks=",checks," failures=",failures," actual_launch_signals=",launches)
	quit(1 if failures>0 else 0)
