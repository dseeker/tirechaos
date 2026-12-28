extends SceneTree
## Actual Golf/Curling physics, ordinary A/B must never activate launch HUD.
var checks:=0
var fails:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;fails+=int(not ok);print(("PASS " if ok else "FAIL ")+msg)
func frames(n:=3)->void:
	for i in n:await process_frame
func joy(code:JoyButton)->void:
	for pressed in [true,false]:
		var e:=InputEventJoypadButton.new();e.device=0;e.button_index=code;e.pressed=pressed;e.pressure=1. if pressed else 0.;root.push_input(e,true);await process_frame
func key(code:Key)->void:
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed;root.push_input(e,true);await process_frame
func mouse(p:Vector2,pressed:bool)->void:
	var e:=InputEventMouseButton.new();e.position=p;e.global_position=p;e.button_index=MOUSE_BUTTON_LEFT;e.button_mask=MOUSE_BUTTON_MASK_LEFT if pressed else 0;e.pressed=pressed;root.push_input(e,true);await frames(2)
func motion(p:Vector2)->void:
	var e:=InputEventMouseMotion.new();e.position=p;e.global_position=p;root.push_input(e,true);await frames(2)
func run()->void:
	var active:bool="--controller-menu-review" in OS.get_cmdline_user_args() and not "--no-controller-menu-review" in OS.get_cmdline_user_args()
	root.size=Vector2i(1280,720);root.content_scale_size=root.size
	var nav:=root.get_node("ModeNavigation")
	for path in ["res://scenes/tire_curling.tscn","res://scenes/tire_golf.tscn"]:
		change_scene_to_file(path);await scene_changed;await frames(8)
		var game:=current_scene;var hud:GolfTimingHUD=game.timing_hud
		var p:=hud.charge_button.get_global_rect().get_center();await motion(p);await mouse(p,true)
		check(hud.charging and game.shot==0 and game.state==0,"actual physical held launch charge "+path)
		await joy(JOY_BUTTON_A);await joy(JOY_BUTTON_B);await frames(3)
		check(hud.charging and game.shot==0 and game.state==0 and not paused,"ordinary A/B cannot interrupt held launch or start a shot "+path)
		var power:float=game.power;var aim:float=game.aim;var off:float=game.offset
		await key(KEY_F8)
		check(nav.hub.visible and paused and not hud.charging and game.shot==0,"actual menu interrupts existing charge safely "+path)
		await mouse(p,false);await joy(JOY_BUTTON_B)
		check((not nav.hub.visible and not paused)==active,"controller back acts only when optional top modal adapter enabled "+path)
		if nav.hub.visible:await key(KEY_ESCAPE)
		check(not paused and not hud.charging and game.shot==0 and game.state==0 and game.power==power and game.aim==aim and game.offset==off,"released original charge cannot leak; exact displayed setup retained "+path)
		# Fresh actual manual launch action through standard pointer UI.
		var manual:=hud.set_button.get_global_rect().get_center();await motion(manual);await mouse(manual,true);await mouse(manual,false)
		var tire:RigidBody3D=game.active_tire if game is TireTrials else game.tire
		check(game.shot==1 and game.state==1 and is_instance_valid(tire) and tire.linear_velocity.length()>0.,"fresh legal single launch actual moving physical tire "+path)
		await joy(JOY_BUTTON_A);await joy(JOY_BUTTON_B);await frames(2)
		check(game.shot==1 and game.state==1 and not paused and tire.linear_velocity.length()>0.,"ordinary running A/B cannot change shot or game state "+path)
		await key(KEY_ESCAPE);check(paused and nav.pause_panel.visible,"actual running pause "+path)
		var pos:=tire.position;var vel:=tire.linear_velocity;var old_camera:int=game.camera_choice
		await frames(4);check(tire.position==pos and tire.linear_velocity==vel and game.camera_choice==old_camera and game.shot==1,"paused real physics and score stable "+path)
		await joy(JOY_BUTTON_B);if nav.pause_panel.visible:await key(KEY_ESCAPE)
		check(not paused and game.shot==1 and game.state==1 and game.camera_choice==old_camera,"modal back resumes same legal shot with no extra action "+path)
		print("CONTROLLER_LAUNCH_WITNESS ",JSON.stringify({"path":path,"active":active,"shot":game.shot,"state":game.state,"power":game.power,"aim":game.aim,"offset":game.offset,"camera":game.camera_choice}))
	print("CONTROLLER LAUNCH QA %d assertions, %d failures"%[checks,fails]);quit(1 if fails>0 else 0)
