extends SceneTree
# Staged local contacts use actual bodies and solver signals.
var game: Node3D
var assertions:=0
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label:String) -> void:
	assertions+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1
func ticks(n:int) -> void:
	for i in n: await physics_frame
func launch_practice(index: int, b: int=0) -> void:
	game.practice_mode=true
	game.load_stage(b,true)
	game._select_tire(index)
	game.launch()
	await ticks(3)
func contact_target(kind:int) -> DescentTarget:
	var target:DescentTarget
	for t in game.world.targets.get_children():
		if t.kind==kind:
			target=t
			break
	if not is_instance_valid(target): return null
	var p:Vector3=target.position
	# Local contact; no direct calls to score or target damage.
	game.tire.position=Vector3(p.x-1.6,p.y,p.z)
	game.tire.linear_velocity=Vector3(10,0,0)
	game.tire.angular_velocity=Vector3(0,0,-18)
	for i in 200:
		await physics_frame
		if target.broken: break
	return target
func run() -> void:
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await ticks(4)
	check(TireSpec.SPECS.size()==10 and game.tire_menu.item_count==10 and game.garage_panel.cards.size()==10,"complete ten-card roster")
	game.garage_panel.toggle()
	check(game.garage_panel.visible and game.garage_panel.cards[9].disabled,"garage shows locked cards")
	game.garage_panel.toggle()
	game._select_tire(9)
	check(game.tire_index==0,"Rocket locked in fresh campaign")
	game.practice_mode=true
	game.load_stage(0,true)
	for i in 10:
		game._select_tire(i)
		check(game.tire_index==i and is_equal_approx(game.tire.mass,float(TireSpec.SPECS[i].mass)),"physical tire %d selectable in practice"%i)
	check(game.rating_for(100,100,0)==1 and game.rating_for(116,100,2)==2 and game.rating_for(116,100,3)==3 and game.rating_for(100,100,4)==1 and game.rating_for(99,100,4)==0,"star thresholds")
	await launch_practice(TireSpec.Type.ICE,5)
	await ticks(10)
	check(game.surface_name=="ICE" and game.tire.physics_material_override.friction<0.10,"Ice has very low ice friction")
	# Isolate 2.5 simulation seconds of combustion from deliberate
	# real-time cinematic slow motion. Still use actual contact/solver.
	var previous_slow:bool=game.slow_enabled
	game.slow_enabled=false
	await launch_practice(TireSpec.Type.FLAMING)
	var crate:=await contact_target(0)
	check(is_instance_valid(crate) and crate.broken and game.powers.ignition_count>0,"Flaming physical crate contact ignites debris")
	for i in 900:
		if game.powers.burning.is_empty() or game.state!="RUNNING":break
		await ticks(1)
	check(game.powers.burning.is_empty() and game.world.debris.get_children().any(func(b):return not b.visible and b.collision_layer==0 and b.collision_mask==0),"burned debris extinguishes and loses collision")
	game.slow_enabled=previous_slow
	await launch_practice(TireSpec.Type.STICKY)
	var barrel:=await contact_target(1)
	check(is_instance_valid(barrel) and barrel.broken and game.tire.mass>25.0 and game.powers.scraps.size()>0,"Sticky physical barrel contact gains solver mass and visible scrap")
	await launch_practice(TireSpec.Type.SPRING)
	var q:=Vector3(6,0,12)
	q.y=game.world.height(q.x,q.z)+4.0
	game.tire.position=q
	game.tire.linear_velocity=Vector3(4,-8,0)
	await ticks(160)
	check(game.powers.springs>0,"Spring physically rebounds after a falling contact")
	await launch_practice(TireSpec.Type.ROCKET)
	await ticks(60)
	check(not game.powers.boost(game) and game.powers.boost_left,"Rocket ground boost denied")
	q=Vector3(9,0,12)
	q.y=game.world.height(q.x,q.z)+4.0
	game.tire.position=q
	game.tire.linear_velocity=Vector3(4,-1,0)
	await ticks(3)
	var before:Vector3=game.tire.linear_velocity
	check(game.powers.boost(game),"Rocket airborne boost accepted")
	await ticks(2)
	check(game.tire.linear_velocity.x>before.x+7.0 and not game.powers.boost_left,"Rocket impulse measurably increases horizontal speed")
	check(not game.powers.boost(game),"Rocket fuel cannot be reused")
	print("GARAGE QA %d assertions, %d failures"%[assertions,failures])
	quit(1 if failures>0 else 0)
