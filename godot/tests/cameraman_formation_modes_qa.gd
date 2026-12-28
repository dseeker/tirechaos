extends SceneTree
# Real mode scenes and real launch controls. Camera tests never set body
# velocities, transforms, contacts or score. Storm has its own longer test.
var checks:=0
var failures:=0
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
func requested()->bool:
	return "--camera-cameraman-formation" in OS.get_cmdline_user_args() and not "--no-camera-cameraman-formation" in OS.get_cmdline_user_args()
func observe(game:Node,body:Node3D,drone:RefCounted,label:String,max_ticks:int=200)->void:
	var initial:Vector3=body.global_position
	var max_move:=0.0
	var framed:=0
	var samples:=0
	var backend_samples:=0
	var errors:=0
	for i in max_ticks:
		await physics_frame
		if not is_instance_valid(body):break
		if not drone.active:continue
		samples+=1
		var d:Dictionary=drone.snapshot()
		if d.get("camera_safety_rejected",false):errors+=1
		if d.backend=="cameraman":
			backend_samples+=1
			if not d.cameraman.sphere_clear or d.cameraman.fallback_count>0 or d.cameraman.recovery_count>0 or d.cameraman.unresolved_count>0:errors+=1
		max_move=maxf(max_move,initial.distance_to(body.global_position))
		if game.camera.is_position_in_frustum(body.global_position):framed+=1
	print("MODE ",label," actual movement=",max_move," framed=",framed,"/",samples," formation=",JSON.stringify(drone.snapshot()))
	check(samples>60 and max_move>.25,label+" real moving subject and active formation")
	check(framed>=samples*.90 and game.camera.global_position.is_finite(),label+" actual tire remains framed and camera finite")
	check(backend_samples>=samples*.95 and errors==0 if requested() else backend_samples==0,label+" actual selected backend/fallback and clear plugin camera")
func run()->void:
	var game:Node=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await ticks(8)
	press(game,2)
	check(game.camera.manual==DescentCamera.Shot.FORMATION,"descent C cycles to independent formation")
	game.launch()
	var impacts:=0
	var mode_errors:=0
	var slow_errors:=0
	var frames:=0
	var framed:=0
	var backend_frames:=0
	var backend_errors:=0
	for i in 2000:
		await physics_frame
		if game.state!="RUNNING":break
		impacts=game.impact_count
		if game.camera.shot!=DescentCamera.Shot.FORMATION:mode_errors+=1
		if not is_equal_approx(Engine.time_scale,1.0):slow_errors+=1
		frames+=1
		var d:Dictionary=game.camera.formation.snapshot()
		if d.get("camera_safety_rejected",false):backend_errors+=1
		if d.backend=="cameraman":
			backend_frames+=1
			if not d.cameraman.sphere_clear or d.cameraman.fallback_count>0 or d.cameraman.recovery_count>0 or d.cameraman.unresolved_count>0:backend_errors+=1
		if game.camera.is_position_in_frustum(game.tire.global_position):framed+=1
	check(impacts>0 and game.stage_score>0,"descent actual contact scoring during formation")
	check(mode_errors==0 and slow_errors==0 and framed>frames*.95,"descent formation ignores real impact camera and automatic slow motion")
	check(backend_frames>frames*.95 and backend_errors==0 if requested() else backend_frames==0,"actual descent selected backend")
	print("DESCENT frames=",frames," framed=",framed," impacts=",impacts," score=",game.stage_score)
	await remove(game)
	game=load("res://scenes/tire_lab.tscn").instantiate()
	root.add_child(game)
	await ticks(5)
	press(game,3)
	check(game.camera.view==LabCamera.View.FORMATION,"lab C cycles formation")
	game.launch()
	await observe(game,game.tire,game.camera.formation,"tire lab",250)
	check(game.camera.impact_shot==0.0,"lab impact director does not interrupt formation")
	await remove(game)
	for scene in ["tire_bowling","tire_curling","dizzy_derby","ring_toss","tire_golf","avalanche_artist","speed_demon","chaos_creator"]:
		game=load("res://scenes/"+scene+".tscn").instantiate()
		root.add_child(game)
		await ticks(5)
		press(game)
		check(game.drone_enabled,scene+" C enables formation")
		# Camera test chooses explicit equivalent input; no assisted defaults.
		if "power_slider" in game:game.power_slider.value=8.0
		else:game.power=8.0
		if scene=="ring_toss":game.extra_slider.value=42.0
		check(game.launch(),scene+" actual launch")
		var body:Node3D=game.active_tire if scene in ["tire_bowling","tire_curling"] else game.tire
		await observe(game,body,game.formation,scene,200)
		press(game)
		check(not game.drone_enabled,scene+" C returns to normal camera")
		await remove(game)
	print("FORMATION MODES QA ",checks," assertions, ",failures," failures")
	quit(0 if failures==0 else 1)
