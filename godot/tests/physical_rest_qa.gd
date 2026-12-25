extends SceneTree
# Controlled local probes explicitly place a real tire near the old finish and
# a real breakable tray beyond it. No fabricated score or contact events. A
# flat support fixture checks actual sleeping/settling independent of terrain.
const Rest=preload("res://scripts/run_rest_detector.gd")
var checks:=0
var failures:=0
var game:Node3D
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func check_detector()->void:
	var r:=Rest.new()
	var ended:=false
	for i in 600:
		ended=ended or r.step(Vector3(i/120.0,0,0),Vector3.RIGHT,Vector3.ZERO,.3,true,false,1.0/120.0)
	check(not ended,"sustained translation is never a rest")
	r.reset()
	for i in 600:
		ended=ended or r.step(Vector3(i*.10/120.0,0,0),Vector3.RIGHT*.10,Vector3.ZERO,.3,true,false,1.0/120.0)
	check(not ended,"slow creep resets anchored rest window")
	r.reset()
	for i in 600:
		ended=ended or r.step(Vector3.ZERO,Vector3.ZERO,Vector3(0,0,3),.3,true,false,1.0/120.0)
	check(not ended,"in-place spin is not rest")
	r.reset()
	for i in 600:
		ended=ended or r.step(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,.3,false,false,1.0/120.0)
	check(not ended,"unsupported apex/flight cannot settle")
	r.reset()
	for i in 120:r.step(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,.3,true,false,1.0/120.0)
	r.step(Vector3.ZERO,Vector3.RIGHT,Vector3.ZERO,.3,true,false,1.0/120.0)
	check(r.duration==0.0,"meaningful impact resets prior rest duration")
	for i in 245:
		ended=ended or r.step(Vector3(sin(i)*.005,0,0),Vector3.RIGHT*.01,Vector3(0,.01,0),.3,true,false,1.0/120.0)
	check(ended and r.duration>=Rest.HOLD_SECONDS,"supported numerical jitter yields genuine settle tolerance")

func _stage_real_tray(x:float,z:float)->DescentTarget:
	var tray:=DescentTarget.new()
	tray.name="PostValleyFixture"
	tray.target_id="B0-POST-VALLEY-FIXTURE"
	tray.kind=0
	tray.career_light_mass=.16
	tray.position=Vector3(x,game.world.height(x,z)+.12,z)
	game.world.targets.add_child(tray)
	return tray

func run()->void:
	check_detector()
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game)
	await ticks(5)
	game.slow_enabled=false
	var x:float=game.world.finish_x
	var tray:=_stage_real_tray(x+5.0,0)
	await ticks(3)
	game.power_slider.value=game.power_slider.max_value
	game.aim_slider.value=0.0
	game.launch()
	await ticks(2)
	# Explicit staged approach, not natural full summit run. Actual Jolt
	# contact with tray is the only way to gain the post-milestone target hit.
	var r:float=game.effective_spec().radius
	var start:=Vector3(x-1.6,game.world.height(x-1.6,0)+r+.03,0)
	game.tire.global_position=start
	game.tire.rotation=Vector3.ZERO
	game.tire.linear_velocity=Vector3(12,0,0)
	game.tire.angular_velocity=Vector3(0,0,-12.0/r)
	game.last_position=start;game.last_x=start.x
	game.time=300.0 # simulate a long elapsed run, formerly timed out at 28s
	var first_path:=-1.0
	var first_score:=-1
	var crossed_running:=false
	for i in 420:
		await physics_frame
		if game.valley_seen and first_path<0.0:
			first_path=game.total_path;first_score=game.stage_score
			crossed_running=game.state=="RUNNING" and not game.tire.freeze and game.tire.linear_velocity.length()>1.0 and game.auto_return_remaining<0
		if tray.broken or game.state!="RUNNING":break
	check(crossed_running,"real moving tire crosses former finish after old timeout, remains RUNNING")
	check(game.total_path>first_path+2.0 and tray.broken and game.career_hits.hits.has(tray.target_id) and game.stage_score>first_score,"actual post-valley tray contact advances physical path and unique score")
	print("POST VALLEY first_path=",first_path," final_path=",game.total_path," score_at_valley=",first_score," score_after=",game.stage_score," tray_broken=",tray.broken," state=",game.state)
	check(game.state=="RUNNING" and not game.tire.freeze,"contact beyond valley still leaves running body")
	# Fixture only: return across valley threshold; no score or hit injection.
	# Travel naturally a second time and ensure the previous milestone and hit
	# cannot be replayed as scores.
	var score:int=game.stage_score
	var hits:int=game.career_hits.hits.size()
	game.tire.global_position=start
	game.tire.linear_velocity=Vector3(6,0,0)
	game.tire.angular_velocity=Vector3(0,0,-6.0/r)
	game.last_position=start;game.last_x=start.x
	for i in 90:
		await physics_frame
		if game.tire.position.x>x+.5 or game.state!="RUNNING":break
	check(game.valley_seen and game.stage_score==score and game.career_hits.hits.size()==hits,"recrossing milestone awards no duplicate bonus or unique hit")
	# Actual flat test support within the map. Stop is decided solely by
	# physical contact and low motion over the full jitter-tolerant window.
	var pad:=StaticBody3D.new();pad.collision_layer=1;pad.collision_mask=4
	var collider:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(8,.4,8);collider.shape=shape;pad.add_child(collider)
	game.world.add_child(pad)
	pad.global_position=Vector3(10,game.world.height(10,50)+5.0,50)
	var p:=pad.global_position+Vector3.UP*(.2+r+.06)
	game.tire.global_position=p;game.tire.rotation=Vector3.ZERO
	game.tire.linear_velocity=Vector3(.06,0,0);game.tire.angular_velocity=Vector3.ZERO
	game.tire.sleeping=false
	game.last_position=p;game.last_x=p.x
	for i in 1200:
		await physics_frame
		if game.state=="RESULTS":break
	var rest:Dictionary=game.run_rest.snapshot()
	print("FINAL REST ",rest," state=",game.state)
	check(game.state=="RESULTS" and game.tire.freeze and not game.run_failed and rest.rest_seconds>=Rest.HOLD_SECONDS and rest.linear_mps<=Rest.LINEAR_LIMIT and rest.rim_mps<=Rest.RIM_LIMIT,"actual tire settles on support before normal completion")
	check(game.auto_return_remaining>2.8 and game.auto_return_remaining<=3.0,"countdown starts only after true rest")
	game.start_replay()
	check(game.replaying and game.auto_return_remaining<0.0,"replay cancels auto-ready as before")
	game._play_replay(999)
	var saved:int=game.stage_score
	game.advance()
	check(game.state=="READY" and game.stage_score==saved and not game.valley_seen,"manual retry preserves score and resets per-throw milestone")
	game.launch();await ticks(2)
	var edge:=Vector3(10,game.world.height(10,119.8)+r+.05,119.8)
	game.tire.global_position=edge;game.tire.linear_velocity=Vector3(0,0,10)
	game.last_position=edge;game.last_x=edge.x
	for i in 120:
		await physics_frame
		if game.state=="RESULTS":break
	check(game.state=="RESULTS" and game.run_failed and not game.career.last_result.passed,"actual physical boundary crossing fails without a clear")
	check(game.stage_score==saved,"off-map result awards no completion bonus")
	await ticks(380)
	check(game.state=="READY" and game.tire.freeze and game.stage_score==saved,"three-second boundary result returns READY, never launches or erases score")
	print("PHYSICAL REST QA ",checks," assertions, ",failures," failures")
	quit(1 if failures>0 else 0)
