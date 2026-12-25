extends SceneTree
# Explicitly stage local approaches for feature tests; real rigid-body
# contacts, field forces, and gate crossings produce the observed scores.
var game:Node3D
var assertions:=0
var failures:=0
func _initialize() -> void:call_deferred("run")
func check(ok:bool,label:String) -> void:
	assertions+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int) -> void:
	for i in n:await physics_frame
func stage(b:int,power:int=0) -> void:
	game.practice_mode=true
	game.load_stage(b,true)
	await ticks(3)
	game.power_slider.value=14
	check(game.campaign_powerups.choose(game,power),"select "+CampaignPowerups.LABELS[power])
	game.launch()
	await ticks(2)
func prop(exclude:Node=null) -> DescentTarget:
	for t in game.world.targets.get_children():
		if t.kind<3 and t!=exclude and not t.broken:return t
	return null
func approach(actor:RigidBody3D,t:DescentTarget,speed:float=12.0,radius:float=0.4) -> void:
	var p:Vector3=t.global_position-Vector3.RIGHT*2.7
	p.y=game.world.height(p.x,p.z)+radius+0.07
	actor.global_position=p
	actor.rotation=Vector3.ZERO
	actor.linear_velocity=Vector3.RIGHT*speed
	actor.angular_velocity=Vector3(0,0,-speed/radius)
func run() -> void:
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await ticks(3)
	check(not game.campaign_powerups.available(CampaignPowerups.Power.CLUSTER),"campaign cluster locked until reaching stage 3")
	check(game.campaign_powerups.available(CampaignPowerups.Power.GHOST),"introductory ghost allowance earned")
	game.practice_mode=true
	game.load_stage(2,true)
	check(game.campaign_powerups.available(CampaignPowerups.Power.CLUSTER),"later stage earns free cluster")
	await stage(0,CampaignPowerups.Power.CLUSTER)
	check(game.campaign_powerups.cluster.size()==2,"three simultaneous real tires including primary")
	var companion:RigidBody3D=game.campaign_powerups.cluster[0]
	check(companion.mass==game.tire.mass and companion.linear_velocity.length()>10.0,"cluster companion has actual impulse and mass")
	var t:DescentTarget=prop()
	approach(companion,t)
	for i in 80:
		await ticks(1)
		if t.broken:break
	check(t.broken and game.stage_score>0,"cluster tire collides with real target and contributes score")
	check(not game.campaign_powerups.available(CampaignPowerups.Power.CLUSTER),"cluster charge spent")
	game._finish("RUN COMPLETE")
	game.advance()
	await ticks(3)
	check(not game.campaign_powerups.available(CampaignPowerups.Power.CLUSTER) and game.campaign_powerups.cluster.is_empty(),"ordinary retry doesn't refill spent charges or retain prior cluster")
	await stage(0,CampaignPowerups.Power.GROW)
	var shape: CylinderShape3D=game.tire.get_child(0).shape
	var base:Dictionary=TireSpec.SPECS[game.tire_index]
	check(is_equal_approx(shape.radius,base.radius*1.65) and is_equal_approx(shape.height,base.width*1.65),"Size Mutator changes real cylinder collision")
	check(is_equal_approx(game.tire.mass,base.mass*pow(1.65,3)) and game.tire_visual.mesh.get_aabb().size.x>base.radius*2.5,"giant tire changes actual mass and render geometry")
	check(is_equal_approx(game.tire.deformation.radius,shape.radius),"giant carcass deformation follows grown collider radius")
	check(not game.campaign_powerups.available(CampaignPowerups.Power.SHRINK),"size variants share one consumable charge")
	await stage(0,CampaignPowerups.Power.SHRINK)
	shape=game.tire.get_child(0).shape
	check(is_equal_approx(shape.radius,base.radius*0.62) and is_equal_approx(game.tire.mass,base.mass*pow(0.62,3)),"tiny variant changes actual collider and mass")
	check(is_equal_approx(game.tire.deformation.radius,shape.radius),"shrunken carcass deformation follows scaled collider")
	await stage(0,CampaignPowerups.Power.SLOW)
	check(game.campaign_powerups.activate(game),"Q arms five-second time slow once")
	await ticks(30)
	check(is_equal_approx(Engine.time_scale,0.35),"time slow changes simulation speed not just camera")
	var p0:Vector3=game.tire.global_position
	for i in 900:
		await ticks(1)
		if game.campaign_powerups.slow_remaining<=0:break
	check(is_equal_approx(game.campaign_powerups.slow_elapsed,5.0),"time slow lasts exactly five unscaled seconds")
	check(game.tire.global_position.distance_to(p0)>0.1 and is_equal_approx(Engine.time_scale,1.0),"tire continues moving, time scale restores")
	check(not game.campaign_powerups.activate(game),"time slow can't be spent twice")
	await stage(0,CampaignPowerups.Power.MAGNET)
	var loose:RigidBody3D=game.campaign_powerups.magnetic_props[0]
	var pos:Vector3=loose.global_position-Vector3.RIGHT*4
	pos.y=game.world.height(pos.x,pos.z)+0.45
	game.tire.global_position=pos
	game.tire.linear_velocity=Vector3.ZERO
	game.tire.angular_velocity=Vector3.ZERO
	var initial:Vector3=loose.global_position
	var dir:Vector3=(pos-initial).normalized()
	check(game.campaign_powerups.activate(game),"magnet charge activates")
	await ticks(35)
	check(game.campaign_powerups.magnet_seen.has(loose.get_instance_id()),"magnetic field applies real force to nearby loose metal")
	check((loose.global_position-initial).dot(dir)>0.05,"metal prop physically attracted toward tire")
	check(not game.campaign_powerups.activate(game),"magnet cannot be activated twice")
	await stage(0,CampaignPowerups.Power.GHOST)
	t=prop()
	var center:Vector3=t.global_position
	approach(game.tire,t)
	for i in 100:
		await ticks(1)
		if not game.campaign_powerups.ghost_armed and not is_instance_valid(game.campaign_powerups.ghost_passed):break
	check(not game.campaign_powerups.ghost_armed and not t.broken,"first actual overlapped obstacle phased without scoring")
	check(game.tire.global_position.x>center.x and game.tire.get_collision_exceptions().is_empty(),"ghost tire physically passes through and restores collisions")
	await ticks(10)
	check(not t.broken,"passed obstacle doesn't suffer delayed collision after restoration")
	# Return for a genuine second pass at that same now-solid obstacle.
	approach(game.tire,t)
	for i in 80:
		await ticks(1)
		if t.broken:break
	check(t.broken,"next obstacle encounter collides normally after one ghost")
	await stage(1)
	var gate:Dictionary=game.challenges.rings[1]
	var c:Vector3=gate.center
	game.tire.global_position=c-Vector3.RIGHT*2.1
	game.tire.linear_velocity=Vector3.RIGHT*12
	game.tire.angular_velocity=Vector3(0,0,-30)
	for i in 70:
		await ticks(1)
		if gate.passed:break
	check(gate.passed and game.challenges.trick_count>=1,"actual swept whole tire passes hoop opening")
	var count:int=game.challenges.trick_count
	game.tire.global_position=c-Vector3.RIGHT*2.1
	game.tire.linear_velocity=Vector3.RIGHT*12
	await ticks(40)
	check(game.challenges.trick_count==count,"same hoop cannot award again")
	game._finish("RUN COMPLETE")
	check(game.challenges.mission_complete,"Highland mission earned by actual skill shot")
	await stage(1)
	var ramp:StaticBody3D=game.challenges.ramp
	pos=ramp.global_position-Vector3.RIGHT*2.65
	pos.y=game.world.trail.grid_height(game.world,pos.x,pos.z)+0.44
	game.tire.global_position=pos
	game.tire.rotation=Vector3.ZERO
	game.tire.linear_velocity=Vector3.RIGHT*14
	game.tire.angular_velocity=Vector3(0,0,-35)
	for i in 220:
		await ticks(1)
		if game.challenges.ramp_awarded or game.state=="RESULTS":break
	check(game.challenges.ramp_awarded,"physical ramp contact produces genuine jump style bonus")
	await stage(0)
	var wall:StaticBody3D
	for body in game.get_tree().get_nodes_in_group("field_wall"):
		if game.world.is_ancestor_of(body):
			wall=body
			break
	check(is_instance_valid(wall),"real wall available for skill ricochet")
	if is_instance_valid(wall):
		var direction:Vector3=(wall.global_basis.x+wall.global_basis.z*0.45).normalized()
		pos=wall.global_position-direction*2.7
		pos.y=game.world.trail.grid_height(game.world,pos.x,pos.z)+0.4
		game.tire.global_position=pos
		game.tire.rotation=Vector3(0,-atan2(direction.z,direction.x),0)
		game.tire.linear_velocity=direction*14.0
		game.tire.angular_velocity=direction.cross(Vector3.UP)*35.0
		for i in 100:
			await ticks(1)
			if not game.challenges.ricochet_body.is_empty():break
		check(not game.challenges.ricochet_body.is_empty(),"real wall deflection arms ricochet")
		if not game.challenges.ricochet_body.is_empty():
			var victim:=prop()
			approach(game.tire,victim,12.0)
			for i in 100:
				await ticks(1)
				if victim.broken:break
			check(victim.broken and game.challenges.ricochet_count==1,"actual follow-up target collision earns ricochet chain bonus")
	game.load_stage(0,true)
	await ticks(3)
	game.challenges.start_timing()
	await ticks(84)
	check(absf(game.challenges.release_phase()-0.5)<0.075,"timing meter is controllable at unscaled center")
	game.launch()
	check(game.challenges.trick_count==1 and game.stage_score>=120,"precise release earns style points")
	print("Campaign content QA %d assertions, %d failures"%[assertions,failures])
	quit(1 if failures>0 else 0)
