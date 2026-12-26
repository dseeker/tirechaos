extends SceneTree
# Explicit fixture at a real previously observed legal end-of-throw lie
# on hole 18. The failed hosted run clamped -85.6 degrees to -35, then
# repeatedly rolled off-map. Nothing is moved after the new release.
var checks:=0
var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1;bad+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func run()->void:
	var game:AdvancedTireTrials=load("res://scenes/tire_golf.tscn").instantiate()
	root.add_child(game);await ticks(4)
	game.stage=17;game._build_stage();await ticks(4)
	var prior_x:=40.6085090637207;var prior_z:=1.96311748027802
	game.lie=Vector3(prior_x,game._height(prior_x,prior_z),prior_z)
	game._aim_ready();await ticks(3)
	var d:=game.goal-game.lie
	var bearing:=rad_to_deg(atan2(d.z,d.x))
	check(bearing<-80.0 and bearing>-90.0 and game.score==0 and game.hole_strokes==0,"actual previously reached hole-18 lie requires a perpendicular recovery")
	game.angle_slider.value=bearing;game.power_slider.value=3.75
	check(absf(game.aim-bearing)<=.26,"actual selected heading accepts perpendicular recovery instead of clamping")
	print("RECOVERY_LAUNCH heading_requested=",bearing," actual=",game.aim," lie=",game.lie," green=",game.goal)
	check(game.launch(),"real recovery rigid tire launch")
	for i in 3000:
		await physics_frame
		if game.state!=AdvancedTireTrials.State.RUNNING:break
	var hit_dist:=Vector2(game.tire.position.x-game.goal.x,game.tire.position.z-game.goal.z).length()
	print("RECOVERY_RESULT ",JSON.stringify(game.last_result)," distance_to_green=",hit_dist)
	check(game.state==AdvancedTireTrials.State.RESULT and game.last_result.get("reached",false) and hit_dist<=game.goal_radius,"actual tire enters physical green after lateral aim, not fake capture")
	check(game.hole_strokes==1 and game.last_result.get("points",0)==100+25*(game.par-1) and game.choice.recordless(),"actual stroke/score conserved in recordless explicit fixture")
	print("GOLF HEADING RECOVERY QA ",checks-bad,"/",checks)
	quit(bad)
