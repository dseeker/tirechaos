extends SceneTree
## Controlled solver fixtures on actual Swiss stage. Never call _finish_run,
## give a score/hit, or freeze the tire to manufacture natural completion.
const Rest=preload("res://scripts/run_rest_detector.gd")
var tests:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	tests+=1;failures+=int(not ok);print(("PASS " if ok else "FAIL ")+label)
func frames(n:int)->void:
	for i in n:await physics_frame
func fixture()->CareerProgress:
	var p:=CareerProgress.new()
	for i in 4:p.clean_stars[i]=2;p.clean_scores[i]=ceili(float(CareerProgress.STAGE_GOALS[i])*1.15)
	p.selected_tire="suv";return p
func run()->void:
	var game=load("res://scenes/swiss_nextgen_stage.tscn").instantiate()
	root.add_child(game)
	game.use_profile(fixture(),CareerProgress.Mode.CAREER,true)
	await frames(4)
	check(game.state=="READY" and game.launch(12.0,90.0),"actual Swiss earned SUV starts a normal launch")
	await frames(2)
	# Real rigid-body probe high above terrain; no support or sleep even
	# after the old five-second stillness threshold. Gravity is disabled
	# for this explicit test fixture only, not the production stage.
	var seat:Vector3=game.tire.position+Vector3.UP*30.0
	game.tire.gravity_scale=0.0
	game.tire.can_sleep=false
	game.tire.global_position=seat
	game.tire.linear_velocity=Vector3.ZERO
	game.tire.angular_velocity=Vector3.ZERO
	game.last_position=seat
	await frames(6*120)
	check(game.state=="RUNNING" and not game.tire.freeze and game.tire.get_contact_count()==0 and game.run_rest.duration==0.0,"actual unsupported stationary body remains running beyond old threshold")
	if game.state!="RUNNING":quit(1);return
	# Actual flat collision pad inside the geographic map, physically above
	# terrain to isolate support from slope. Lay the tire on its side.
	var pad:=StaticBody3D.new();pad.collision_layer=1;pad.collision_mask=4
	var collider:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(8,.4,8);collider.shape=shape;pad.add_child(collider)
	game.add_child(pad);pad.global_position=seat-Vector3.UP*10.0
	game.tire.gravity_scale=1.0;game.tire.can_sleep=true
	game.tire.rotation=Vector3(PI*.5,0,0)
	var pos:=pad.global_position+Vector3.UP*(.2+float(game.spec.width)*.5+.06)
	game.tire.global_position=pos;game.last_position=pos
	game.tire.linear_velocity=Vector3(.06,0,0);game.tire.angular_velocity=Vector3.ZERO;game.tire.sleeping=false
	for i in 1200:
		await physics_frame
		if game.state!="RUNNING":break
	var rest:Dictionary=game.run_rest.snapshot()
	print("SWISS PHYSICAL REST ",JSON.stringify(rest))
	check(game.state=="RUN COMPLETE" and game.tire.freeze and rest.rest_seconds>=Rest.HOLD_SECONDS and rest.rest_drift_m<=Rest.DRIFT_LIMIT and rest.linear_mps<=Rest.LINEAR_LIMIT and rest.rim_mps<=Rest.RIM_LIMIT and (rest.supported or rest.sleeping),"actual flat supported body settles before natural completion")
	check(game.auto_return_remaining>2.8 and game.auto_return_remaining<=3.0 and not game.stage_result.get("passed",false),"natural completion starts retry countdown but no synthetic career clear")
	check(game._motion_failure(Vector3(INF,0,0),Vector3.ZERO,Vector3.ZERO)=="UNSTABLE" and game._motion_failure(pos,Vector3(NAN,0,0),Vector3.ZERO)=="UNSTABLE" and game._motion_failure(pos,Vector3.ZERO,Vector3(0,0,INF))=="UNSTABLE","all nonfinite motion axes classify as unstable before world sampling")
	check(game.retry(),"after natural result, explicit retry remains available")
	await frames(3)
	check(game.launch(12.0,90.0),"second actual Swiss launch")
	await frames(2)
	# Actual finite off-map position, distinguish from numerical failure and
	# avoid streaming an out-of-bounds terrain chunk.
	var outside:=Vector3(100000.0,seat.y,100000.0)
	game.tire.global_position=outside;game.tire.linear_velocity=Vector3(2,0,0);game.last_position=outside
	await frames(2)
	check(game.state=="OFF MAP" and not game.stage_result.get("passed",false) and int(game.stage_result.get("stars",0))==0,"finite off-map failure records no stage clear")
	print("SWISS PHYSICAL REST QA %d assertions, %d failures"%[tests,failures]);quit(failures)
