extends SceneTree
# Natural mass-release contacts; no injected collisions, score or velocities.
var game:AvalancheGame
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func press_c()->void:
	var e:=InputEventKey.new()
	e.keycode=KEY_C
	e.pressed=true
	game._unhandled_input(e)
func run()->void:
	game=load("res://scenes/avalanche.tscn").instantiate()
	root.add_child(game)
	await ticks(5)
	check(game.phase=="PLANNING" and game.camera_view==0,"planner starts with default Skate selected")
	game.tire_count=100
	game.pattern=1
	check(game.begin(false),"confirm natural 100-tire dump")
	var default_frames:=0
	var hit_frames:=0
	var mode_errors:=0
	var progress_errors:=0
	var time_errors:=0
	var max_contact_jump:=0.0
	var previous_hits:=0
	var previous_progress:=game.storm_progress
	var previous_camera:=game.camera.position
	var cycles:=0
	var manual_frames:=0
	var drone_frames:=0
	var plugin_frames:=0
	var plugin_errors:=0
	var drone_ahead:=-INF
	var drone_behind:=INF
	var drone_elevation_min:=INF
	var drone_elevation_max:=-INF
	var drone_distance_min:=INF
	var drone_distance_max:=-INF
	var drone_framed:=0
	var drone_step:=0.0
	var manual_hits:=0
	var expected_view:=0
	var hit_start:=0
	for i in 72000:
		await physics_frame
		if game.phase=="RESULTS":break
		if game.phase!="RELEASE":continue
		if not is_equal_approx(Engine.time_scale,1.0):time_errors+=1
		if game.storm_progress+0.001<previous_progress:progress_errors+=1
		previous_progress=game.storm_progress
		var changed:=game.hits>previous_hits
		var step:=game.camera.position.distance_to(previous_camera)
		if expected_view==0 and cycles==0:
			default_frames+=1
			if game.camera_mode!="SKATE CAM":mode_errors+=1
			if changed:
				hit_frames+=1
				max_contact_jump=maxf(max_contact_jump,step)
			# Wait for actual collisions before the first C press.
			if game.hits>=5 and default_frames>200:
				press_c()
				expected_view=1
				cycles=1
				hit_start=game.hits
		else:
			manual_frames+=1
			if changed:manual_hits+=1
			if game.camera_view!=expected_view:mode_errors+=1
			if expected_view==1 and game.formation.active:
				drone_frames+=1
				var sample:Dictionary=game.formation.snapshot()
				if sample.get("camera_safety_rejected",false):plugin_errors+=1
				if sample.backend=="cameraman":
					plugin_frames+=1
					if not sample.cameraman.sphere_clear or sample.cameraman.fallback_count>0 or sample.cameraman.recovery_count>0 or sample.cameraman.unresolved_count>0:plugin_errors+=1
				drone_ahead=maxf(drone_ahead,sample.ahead_m)
				drone_behind=minf(drone_behind,sample.ahead_m)
				drone_elevation_min=minf(drone_elevation_min,sample.elevation_deg)
				drone_elevation_max=maxf(drone_elevation_max,sample.elevation_deg)
				drone_distance_min=minf(drone_distance_min,sample.distance_m)
				drone_distance_max=maxf(drone_distance_max,sample.distance_m)
				if is_instance_valid(game.formation_subject) and game.camera.is_position_in_frustum(game.formation_subject.global_position):drone_framed+=1
				drone_step=maxf(drone_step,step)
			if ((cycles==1 and manual_frames==1800) or (cycles>=2 and manual_frames%100==0)) and cycles<6:
				press_c()
				expected_view=(expected_view+1)%game.STORM_VIEWS.size()
				cycles+=1
		previous_hits=game.hits
		previous_camera=game.camera.position
	check(game.phase=="RESULTS" and game.released==100,"all 100 real tires reach natural results")
	check(default_frames>200 and hit_frames>0,"default Skate sampled during genuine first contacts")
	print("CAMERA MODE ERRORS ",mode_errors," PROGRESS ERRORS ",progress_errors)
	check(mode_errors==0 and progress_errors==0,"no per-hit camera changes or backwards progress jumps")
	check(time_errors==0,"storm remains normal simulation time")
	check(cycles==6 and game.camera_view==0,"C cycles six manual choices and returns to Skate")
	check(drone_frames>1600 and drone_ahead>2.0 and drone_behind< -2.0,"formation flies ahead and behind a physical storm tire")
	check(plugin_frames>drone_frames*.95 and plugin_errors==0,"actual Cameraman backend only on manual storm formation")
	check(drone_elevation_max-drone_elevation_min>15.0 and drone_distance_max-drone_distance_min>3.0,"formation rises/dives and moves close/wide")
	check(drone_framed>drone_frames*.95 and drone_step<1.6,"formation keeps actual tire framed without teleporting")
	print("DRONE STORM frames=",drone_frames," framed=",drone_framed," ahead=",drone_ahead," behind=",drone_behind," elevation=",drone_elevation_min,"..",drone_elevation_max," distance=",drone_distance_min,"..",drone_distance_max," max_step=",drone_step)
	check(game.hits>=5 and game.score_base>0 and game.chains>0,"contact scores and chains remain genuine")
	check(game.foley.audio_events>=game.hits*2 and game.fragments.size()>0,"impact foley and physical fragments retained")
	check(game.camera.position.is_finite() and game.camera.global_basis.is_finite(),"finite camera at end")
	print("STABLE STORM frames=",default_frames," contact_frames=",hit_frames," manual_frames=",manual_frames," hits during manual=",game.hits-hit_start," max_contact_jump_m=",max_contact_jump," camera=",game.camera_mode," score=",game.score_final)
	print("AVALANCHE CAMERA QA ",checks," assertions, ",failures," failures")
	quit(0 if failures==0 else 1)
