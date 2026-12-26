extends SceneTree
# Isolated actual Node3D geometry and scoring adapter fixture. No full map,
# no save data and no claim that these controlled crossings are natural runs.
const Sweep=preload("res://scripts/route_ring_sweep.gd")
const Challenges=preload("res://scripts/campaign_challenges.gd")
class Trail:
	func grid_height(_w,x:float,z:float)->float:return 100.0-x*.23+sin(z*.05)*.12
class World:
	extends Node3D
	var regional_profile=null
	var trail:=Trail.new()
	func height(x:float,z:float)->float:return trail.grid_height(self,x,z)
	func outside_map(_p:Vector3)->bool:return false
	func surface_kind(_x:float,_z:float)->String:return "GRASS"
class Foley:
	var cues:=0
	func collect_ring(_p:Vector3,_index:int,_chain:bool)->void:cues+=1
class Game:
	extends Node3D
	var biome:=1
	var world:=World.new()
	var aim:=0.0
	var heat:=0.0
	var surface_name:="GRASS"
	var foley:=Foley.new()
	var tire:RigidBody3D
	var points:=0
	var traced:Array[String]=[]
	func _ready()->void:add_child(world)
	func effective_spec()->Dictionary:return {"radius":.34}
	func _bonus(amount:int,_kind:String)->void:points+=amount
	func event(kind:String,_data:Dictionary)->void:traced.append(kind)
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
	if ok:passed+=1
	else:failed+=1
	print(("PASS " if ok else "FAIL ")+label)
# Physical tire-shaped Jolt body fixture on a real sloping plane. Only
# the initial legal release state is set; all subsequent positions/contact
# and ring crossing are produced by physics. This is not a full map run.
func make_plane(game:Game,z:float)->void:
	var body:=StaticBody3D.new()
	body.collision_layer=1
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(250,1,80)
	shape.shape=box
	body.add_child(shape)
	body.rotation.z=-atan(.23)
	body.position=Vector3(0,game.world.height(0,z),z)-body.basis.y*.5
	game.world.add_child(body)

func release(game:Game,p:Vector3,speed:float)->RigidBody3D:
	var tire:=RigidBody3D.new()
	tire.mass=1.1
	tire.collision_layer=4
	tire.collision_mask=1
	tire.continuous_cd=true
	tire.contact_monitor=true
	tire.max_contacts_reported=8
	var shape:=CollisionShape3D.new()
	var cylinder:=CylinderShape3D.new()
	cylinder.radius=.34
	cylinder.height=.10
	shape.shape=cylinder
	shape.rotation.x=PI*.5
	tire.add_child(shape)
	game.add_child(tire)
	tire.position=p
	tire.linear_velocity=Vector3(speed,0,0)
	tire.angular_velocity=Vector3(0,0,-speed/.34)
	game.tire=tire
	return tire

func _initialize()->void:call_deferred("run")
func run()->void:
	var fast:=Sweep.crossing(Vector3(-20,0,0),Vector3(20,0,0),Vector3.ZERO,Vector3.RIGHT,2.0,.34)
	check(not fast.is_empty() and absf(fast.t-.5)<.00001,"40m swept segment detects exact center")
	check(Sweep.crossing(Vector3(-1,1.9,0),Vector3(1,1.9,0),Vector3.ZERO,Vector3.RIGHT,2.0,.34).is_empty(),"whole tire must fit aperture")
	check(Sweep.crossing(Vector3(-1,0,0),Vector3(-.2,0,0),Vector3.ZERO,Vector3.RIGHT,2.0,.34).is_empty(),"no premature collection")
	check(not Sweep.crossing(Vector3(1,0,0),Vector3(-1,0,0),Vector3.ZERO,Vector3.RIGHT,2.0,.34).is_empty(),"reverse direction accepted")
	check(Sweep.crossing(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Vector3.RIGHT,2.0,.34).is_empty(),"stationary cannot collect")
	var game:=Game.new()
	root.add_child(game)
	await process_frame
	var c:=Challenges.new()
	c.build(game)
	var initial_visuals:=c.snapshot()
	check(c.rings.size()==8 and c.air_centers.size()==5 and c.ground_centers.size()==3,"actual 3 ground + 5 aerial Node3D geometry")
	check(c.ramp is StaticBody3D and c.ramp.get_child(0) is CollisionShape3D,"actual physical ramp collider")
	for gate in c.rings:
		check(gate.body is Node3D and not gate.body is CollisionObject3D,"collectible has no solid obstacle "+gate.id)
	# Exercise actual sorted swept segments and stage-level one-time ledger.
	for sequence in ["GROUND","AIR"]:
		for gate in c.rings:
			if gate.sequence!=sequence:continue
			var p:Vector3=gate.center
			c.step(game,p-Vector3.RIGHT*2.0,p+Vector3.RIGHT*2.0,Vector3.RIGHT*20)
	check(game.points==8*250+350+750,"eight real scoring intersections and two distinct chain awards")
	check(game.traced.count("trick_gate")==8 and game.traced.count("route_ring_chain")==2 and game.foley.cues==10,"one collect and audio cue per pickup, plus chain cues")
	await create_timer(.5).timeout
	for gate in c.rings:check(gate.passed and not gate.body.visible,"collected ring gone after fade "+gate.id)
	var final_visuals:=c.snapshot()
	c.restore_visuals(initial_visuals)
	check(c.rings[0].body.visible and c.rings[0].passed,"replay restores appearance, never scoring ledger")
	c.restore_visuals(final_visuals)
	check(not c.rings[0].body.visible and c.rings[0].passed,"replay end restores collected appearance")
	c.prepare()
	for gate in c.rings:
		var p:Vector3=gate.center
		c.step(game,p-Vector3.RIGHT*2.0,p+Vector3.RIGHT*2.0,Vector3.RIGHT*20)
	check(game.points==3100,"no point farming across throws")
	check(c.route_status()=="RINGS 8/8","HUD progress accurately reports pickups")
	var next_game:=Game.new()
	root.add_child(next_game)
	await process_frame
	c.build(next_game)
	check(c.route_status()=="RINGS 0/8" and c.sequence_awards.is_empty(),"new stage clears collectible state")
	# Real rolling contact crosses three optional ground hoops without
	# teleporting or sending any score event directly.
	var first:Vector3=c.ground_centers[0]
	make_plane(next_game,first.z)
	var start:=first-Vector3.RIGHT*5.0
	start.y=next_game.world.height(start.x,start.z)+.37
	var tire:=release(next_game,start,12.0)
	# At 120 Hz, 180 frames is only 1.5 seconds: even an ideal
	# 12 m/s body cannot traverse the entire 19 m start-to-third gate.
	# Give the legal release enough real solver travel, without changing
	# any score/geometry/velocity or moving a tire after release.
	var last_ground:Vector3=c.ground_centers[-1]
	var ground_wait:=ceili((last_ground.x-start.x)/12.0*Engine.physics_ticks_per_second)+Engine.physics_ticks_per_second
	for i in ground_wait:
		var old:=tire.position
		await physics_frame
		c.step(next_game,old,tire.position,tire.linear_velocity)
		if c.sequence_awards.has("GROUND"):break
	check(c.sequence_awards.has("GROUND") and next_game.points==1100 and tire.position.x>=last_ground.x and next_game.traced.count("trick_gate")==3 and next_game.traced.count("route_ring_chain")==1,"natural Jolt rolling ground path collects 3 gates and 350 chain")
	print("GROUND FINAL ",tire.position," speed_mps ",tire.linear_velocity.length()," points ",next_game.points)
	# One natural jump attempt, through actual ramp collision and ballistic
	# flight. Fixed legal release energy, no steering or airborne correction.
	var air_game:=Game.new()
	root.add_child(air_game)
	await process_frame
	var air_challenges:=Challenges.new()
	air_challenges.build(air_game)
	var ramp:=air_challenges.ramp
	make_plane(air_game,ramp.position.z)
	var air_start:=ramp.position-Vector3.RIGHT*7.0
	air_start.y=air_game.world.height(air_start.x,air_start.z)+.37
	var air_tire:=release(air_game,air_start,18.0)
	air_tire.body_entered.connect(func(body):air_challenges.ramp_contact(air_game,body))
	var peak_clearance:=0.0
	for i in 300:
		var old:=air_tire.position
		await physics_frame
		air_challenges.step(air_game,old,air_tire.position,air_tire.linear_velocity)
		peak_clearance=maxf(peak_clearance,air_tire.position.y-air_game.world.height(air_tire.position.x,air_tire.position.z)-.34)
		if air_challenges.sequence_awards.has("AIR"):break
	check(air_game.traced.has("ramp_contact") and air_challenges.ramp_awarded and peak_clearance>.7,"actual Jolt ramp contact launches tire")
	check(air_challenges.sequence_awards.has("AIR") and air_game.points==2180,"actual Jolt ballistic flight collects all 5 aerial circles and chain")
	print("AIR FINAL ",air_tire.position," speed_mps ",air_tire.linear_velocity.length()," peak_clearance ",peak_clearance," points ",air_game.points," rings ",air_challenges.route_status())
	air_game.queue_free()
	game.queue_free()
	next_game.queue_free()
	await process_frame
	print("ROUTE RINGS %d/%d (%d failed)"%[passed,passed+failed,failed])
	quit(0 if failed==0 else 1)
