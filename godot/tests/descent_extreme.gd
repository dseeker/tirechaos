extends SceneTree
# Standard user launches from the summit; local feature tests explicitly stage
# a body near the relevant terrain, then allow actual Jolt physics to run.
var game: Node3D
var assertions:=0
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	assertions+=1
	if not ok: failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n: int) -> void:
	for i in n: await physics_frame
func launch_stage(b: int,power: float,aim: float,index: int=0) -> void:
	game.load_stage(b,true)
	await ticks(3)
	game._select_tire(index)
	game.power_slider.value=power
	game.aim_slider.value=aim
	game.launch()
	await ticks(2)
func until_done() -> void:
	for i in 11500:
		await physics_frame
		if game.state=="RESULTS": break
func run() -> void:
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	game.practice_mode=true
	await ticks(3)
	check(game.foley.samples.size()==3 and game.foley.samples[0].data.size()==30870,"three material impact PCM sounds")
	for b in [4,5]:
		await launch_stage(b,8.0 if b==4 else 14.0,0.0,0 if b==4 else 1)
		await until_done()
		print("SUMMIT ",b," distance=",game.distance," max speed=",game.top_speed," jumps=",game.jumps," skips=",game.water_skips," end=",game.tire.position)
		check(game.state=="RESULTS","summit run terminates "+str(b))
		if b==4: check(game.water_skips>0,"Swiss normal summit run reaches lake and skips")
		else: check(game.distance>100 and game.top_speed>20 and game.jumps>0,"Everest normal summit run has long drop, speed and airtime")
	await launch_stage(4,8.0,0.0,0)
	game.tire.position=Vector3(135.0,game.world.lake_y+0.9,0)
	game.tire.linear_velocity=Vector3(14,-2,0)
	for i in 600:
		await physics_frame
		if game.water_skips>0: break
	check(game.water_skips>0,"local Swiss lake approach creates real water skip")
	check(game.stage_score>=200,"lake style points awarded")
	await launch_stage(3,8.0,0.0,0)
	var x:=42.0
	var z:=8.0+2.0*sin(x*0.14)
	game.tire.position=Vector3(x,game.world.height(x,z)+0.42,z)
	game.tire.linear_velocity=Vector3.ZERO
	game.tire.angular_velocity=Vector3.ZERO
	var overheated:=false
	for i in 300:
		await physics_frame
		if game.heat_warning:
			overheated=game.state=="RUNNING" and not game.tire.freeze
			break
	check(overheated,"real lava overheat remains a resisted moving run, not a scripted freeze")
	await launch_stage(0,8.0,0.0,0)
	var cow: DescentTarget
	for t in game.world.targets.get_children():
		if t.kind==3: cow=t;break
	var p:=cow.position
	game.tire.position=Vector3(p.x-2.0,game.world.height(p.x-2.0,p.z)+0.43,p.z)
	game.tire.linear_velocity=Vector3(8,0,0)
	game.tire.angular_velocity=Vector3(0,0,-20)
	await ticks(140)
	check(cow.broken and is_instance_valid(cow.ragdoll),"local wildlife impact reacts with articulated physics")
	check(not game.last_wildlife_momentum.is_empty(),"local wildlife receives coupled mass-based impulse")
	# Four seconds of unscaled impact camera run at 0.3x. Allow the full
	# slowed interval and the actual passive body settling/compaction.
	for i in 1000:
		if is_instance_valid(cow.inert_body): break
		await ticks(1)
	check(cow.knocked_down and not cow.recovered and cow.visible and cow.global_position.is_finite() and is_instance_valid(cow.inert_body),"wildlife remains visibly down in finite position")
	check(cow.broken and cow.collision_layer==0 and cow.collision_mask==0 and not is_instance_valid(cow.ragdoll) and cow.inert_body.collision_layer==2,"fallen physical shape remains while scored proxy disabled")
	# Approach the same downed, already scored target again on a live
	# attempt. It remains physical and visible, but never scores twice.
	if game.state=="RESULTS": game.advance()
	if game.state=="READY": game.launch()
	await ticks(3)
	var before_score:int=game.stage_score
	p=cow.global_position
	game.tire.global_position=Vector3(p.x-1.8,game.world.height(p.x-1.8,p.z)+0.43,p.z)
	game.tire.linear_velocity=Vector3(8,0,0)
	game.tire.angular_velocity=Vector3(0,0,-20)
	await ticks(45)
	check(game.stage_score==before_score and cow.broken,"already-scored inert wildlife cannot score twice")
	print("EXTREME QA %d assertions, %d failures"%[assertions,failures])
	quit(1 if failures>0 else 0)
