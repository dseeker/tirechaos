extends SceneTree
# Real mode scenes and real launch controls. Camera tests never set body
# velocities, transforms, contacts or score. Storm has its own longer test.
var checks:=0
var failures:=0
var output:=""
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func press(game:Node,n:int=1)->void:
	for index in n:
		var e:=InputEventKey.new()
		e.pressed=true
		e.keycode=KEY_C
		if game.has_method("_unhandled_key_input"):game.call("_unhandled_key_input",e)
		else:game.call("_unhandled_input",e)
func remove(game:Node)->void:
	game.queue_free()
	await ticks(3)
func observe(game:Node,body:Node3D,drone:RefCounted,label:String,max_ticks:int=200)->void:
	var initial:Vector3=body.global_position
	var max_move:=0.0
	var framed:=0
	var samples:=0
	for i in max_ticks:
		await physics_frame
		if not is_instance_valid(body):break
		if not drone.active:continue
		samples+=1
		max_move=maxf(max_move,initial.distance_to(body.global_position))
		if game.camera.is_position_in_frustum(body.global_position):framed+=1
	print("MODE ",label," actual movement=",max_move," framed=",framed,"/",samples," formation=",JSON.stringify(drone.snapshot()))
	check(samples>60 and max_move>.25,label+" real moving subject and active formation")
	check(framed>=samples*.90 and game.camera.global_position.is_finite(),label+" actual tire remains framed and camera finite")
func observe_skate(game:Node,body:Node3D,rig:SkateCameraRig,label:String,max_ticks:int=100)->void:
	var init:Vector3=body.global_position
	var samples:=0;var framed:=0;var near_ground:=0;var clear:=0
	var min_eye:=INF;var max_eye:=-INF;var safety:=0
	for i in max_ticks:
		await physics_frame
		if not is_instance_valid(body):break
		if not rig.active or rig.last.is_empty():continue
		samples+=1;framed+=int(bool(rig.last.framed));clear+=int(bool(rig.last.camera_sphere_clear))
		near_ground+=int(float(rig.last.ground_eye_m)<1.3 and float(rig.last.ground_eye_m)>=.27)
		min_eye=minf(min_eye,float(rig.last.ground_eye_m));max_eye=maxf(max_eye,float(rig.last.ground_eye_m));safety+=int(bool(rig.last.safety))
	check(samples>25 and body.global_position.distance_to(init)>.25,label+" real moving default Skate Cam")
	check(framed>samples*.88 and near_ground>samples*.55 and clear==samples,label+" ground-relative operator, actual body framed and sphere safe")
	print("DEFAULT SKATE ",label," frames=",samples," framed=",framed," near_ground=",near_ground," safe=",clear," actual_move=",body.global_position.distance_to(init)," eye=",min_eye,"..",max_eye," explicit_safety_frames=",safety)
	if not output.is_empty():
		RenderingServer.render_loop_enabled=true
		await process_frame;await RenderingServer.frame_post_draw
		var im:=root.get_texture().get_image()
		check(im!=null and not im.is_empty() and im.save_png(output.path_join(label.replace(" ","-")+".png"))==OK,label+" actual native low camera screenshot")
		RenderingServer.render_loop_enabled=false

func run()->void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):output=a.trim_prefix("--capture-dir=")
	if DisplayServer.get_name()=="headless":output=""
	if not output.is_empty():DirAccess.make_dir_recursive_absolute(output);RenderingServer.render_loop_enabled=false
	var game:Node=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game);await ticks(8)
	game.slow_enabled=false;game.power_slider.value=8.0;game.launch()
	await observe_skate(game,game.tire,game.camera.skate,"career Irish actual default",120)
	check(game.camera.shot==DescentCamera.Shot.SKATE,"automatic normal career starts Skate")
	press(game);await ticks(12)
	check(game.camera.manual==DescentCamera.Shot.CHASE,"C first selects human-eye chase")
	press(game);await ticks(12)
	check(game.camera.manual==DescentCamera.Shot.FORMATION,"C next selects formation")
	await remove(game)
	game=load("res://scenes/tire_lab.tscn").instantiate()
	root.add_child(game);await ticks(5);game.launch()
	await observe_skate(game,game.tire,game.camera.skate,"tire lab default",100)
	await remove(game)
	for scene in ["tire_bowling","tire_curling","dizzy_derby","ring_toss","tire_golf","avalanche_artist","speed_demon","chaos_creator"]:
		game=load("res://scenes/"+scene+".tscn").instantiate()
		root.add_child(game)
		await ticks(5)
		# Camera test chooses explicit equivalent input; no assisted defaults.
		if "power_slider" in game:game.power_slider.value=8.0
		else:game.power=8.0
		if scene=="ring_toss":game.extra_slider.value=42.0
		check(game.launch(),scene+" actual launch")
		var body:Node3D=game.active_tire if scene in ["tire_bowling","tire_curling"] else game.tire
		await observe_skate(game,body,game.skate,scene,100)
		press(game);await ticks(12)
		check(game.drone_enabled,scene+" real C selects formation")
		press(game)
		check(not game.drone_enabled and game.camera_choice==2,scene+" C selects alternate normal camera")
		press(game);check(game.camera_choice==0,scene+" next C returns to default Skate")
		await remove(game)
	print("DEFAULT SKATE MODES QA ",checks," assertions, ",failures," failures")
	quit(0 if failures==0 else 1)
