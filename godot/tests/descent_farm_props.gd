extends SceneTree
const CompactTargets=preload("res://tests/compact_target_contract.gd")
# Staged local starts identify actual environmental physical contacts.
# They do not call the break/release function, add points, or force score.
var game:Node3D
var assertions:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	assertions+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for i in n:await physics_frame
func launch_local(id:String,heading:Vector3)->void:
	game.power_slider.value=12.0
	game.aim_slider.value=rad_to_deg(atan2(heading.z,heading.x))
	game.launch()
	await ticks(3)
	var rec:Dictionary=game.world.farm_props.sections[id]
	var body:StaticBody3D=rec.base if rec.kind=="dry_stone" else rec.breakable
	var p:Vector3=body.global_position-heading*2.6
	p.y=game.world.height(p.x,p.z)+game.effective_spec().radius+0.12
	game.tire.global_position=p
	game.last_position=p
	game.last_x=p.x
	game.tire.linear_velocity=heading*12.0
	game.tire.angular_velocity=Vector3.UP.cross(heading)*12.0/game.effective_spec().radius
func test_section(id:String,heading:Vector3,material:String)->void:
	var props:IrishFarmProps=game.world.farm_props
	var rec:Dictionary=props.sections[id]
	var target_count:int=game.world.target_count
	await launch_local(id,heading)
	var hit:=false
	for i in 650:
		await physics_frame
		if rec.released:hit=true;break
		if game.state=="RESULTS":break
	check(hit,"actual tire contact released "+material)
	if not hit:return
	var cap:StaticBody3D=rec.breakable
	check(not cap.visible and cap.collision_layer==0,"released section's original geometry and collision are disabled")
	var pieces:Array[RigidBody3D]=[]
	for child in game.world.debris.get_children():
		if str(child.name).begins_with("FarmDebris_"+id):pieces.append(child)
	check(pieces.size()==rec.pieces.size(),"physical pieces match original construction "+material)
	var velocity:=Vector3.ZERO
	var mass:=0.0
	var before:Dictionary={}
	for piece in pieces:
		velocity+=piece.linear_velocity*piece.mass
		mass+=piece.mass
		before[piece]=piece.position
	check(mass>0 and velocity.is_finite() and velocity.length()>0.05,"pieces have real finite mass and transferred momentum")
	check(game.world.target_count==target_count,"farm environment release adds no fake score targets")
	var actual_movement:=false
	var max_move:=0.0
	for tick in 240:
		await physics_frame
		for piece in pieces:
			if is_instance_valid(piece):
				max_move=maxf(max_move,before[piece].distance_to(piece.position))
		if max_move>0.09:actual_movement=true
	print("FARM MAX MOVEMENT ",material," ",max_move)
	check(actual_movement,"actual Jolt fragments move after collision")
	check(props.snapshot().has(id),"released structural visibility captured")
	props.apply_snapshot([])
	check(cap.visible,"replay restores pre-impact structure")
	props.apply_snapshot(props.snapshot())
	check(not cap.visible,"replay restores post-impact structure")
	print("FARM PHYSICS ",material," mass ",mass," momentum ",velocity," pieces ",pieces.size())

func run()->void:
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await ticks(5)
	var props:IrishFarmProps=game.world.farm_props
	if not is_instance_valid(props):check(false,"farm prop module exists");quit(1);return
	var stats:Dictionary=props.statistics()
	print("FARM STATS ",JSON.stringify(stats))
	check(stats.stone_variants==6 and stats.source_triangles>6000,"six optimized actual scanned stone variants")
	check(stats.base_stones==49 and stats.loose_capstones==21,"seven short natural multi-course side wall fragments, not transverse spans")
	check(stats.shelters==3 and stats.fence_rails==18,"modeled shelters and individually collidable rails")
	check(props.wood.normal_enabled and props.wood.albedo_texture!=null and props.wood.roughness_texture!=null,"real PBR timber maps")
	check(CompactTargets.matches(game.world),"original and authored catalog target set conserved")
	await test_section("Wall_32_01",Vector3.BACK,"dry_stone")
	game.load_stage(0,true)
	await ticks(5)
	await test_section("Fence_00_01",Vector3.BACK,"timber")
	print("FARM PROP QA %d assertions, %d failures"%[assertions,failures])
	quit(1 if failures>0 else 0)
