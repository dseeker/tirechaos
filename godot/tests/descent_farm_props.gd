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
const ContactFixture=preload("res://tests/farm_contact_fixture.gd")
func release_event(id:String)->Dictionary:
	if game.trace.path.is_empty():return {}
	for line in FileAccess.get_file_as_string(game.trace.path).split("\n",false):
		var row=JSON.parse_string(line)
		if row is Dictionary and row.get("event")=="farm_debris_release" and row.get("trial")==game.run_id and row.data.get("section")==id:return row.data
	return {}
func vec(value:Array)->Vector3:return Vector3(value[0],value[1],value[2])
func test_section(id:String,heading:Vector3,material:String)->void:
	var props:IrishFarmProps=game.world.farm_props
	var chosen:Dictionary=ContactFixture.choose_section(game,id,heading)
	check(not chosen.is_empty(),"actual clear tire-shaped run-up and receiving side "+material)
	if chosen.is_empty():return
	id=chosen.section
	var rec:Dictionary=props.sections[id]
	var target_count:int=game.world.target_count
	var witnessed:=PackedStringArray()
	game.tire.body_entered.connect(func(body):if body==rec.base or body==rec.breakable:witnessed.append(str(body.name)))
	await ContactFixture.launch_local(game,id,heading,chosen)
	var hit:=false
	for i in 650:
		await physics_frame
		if rec.released:hit=true;break
		if game.state=="RESULTS":break
	check(hit,"actual tire contact released "+material)
	if not hit:return
	var event:=release_event(id)
	check(not witnessed.is_empty() and not event.is_empty() and event.body in witnessed,"actual Jolt body contact and production release trace "+material)
	if not event.is_empty():
		var measured:=vec(event.measured_impulse)
		var transferred:=vec(event.transferred_impulse)
		var available:=measured.slide(Vector3.UP) if material=="dry_stone" else measured
		check(measured.is_finite() and measured.length()>=(45.0 if material=="dry_stone" else 26.0),"actual measured release impulse exceeds physical threshold "+material)
		check(transferred.is_finite() and transferred.length()>0.05 and transferred.length()<=available.length()*.72+.01,"transferred momentum is bounded by measured contact "+material)
		check(event.bounded_energy>0.0 and event.bounded_energy<=event.tire_energy*.40+.05,"released kinetic energy stays within tire impact budget "+material)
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
		# Release event records actual original construction transform
		# before the first solver integration, unlike this delayed signal-
		# driven observer. Retain the same 9cm real movement threshold.
		before[piece]=piece.global_position
		if not event.is_empty():
			for initial in event.pieces:
				if initial.name==str(piece.name):before[piece]=vec(initial.position);break
	var authored_mass:=0.0
	for part in rec.pieces:authored_mass+=float(part.mass)
	check(absf(mass-authored_mass)<.01 and (event.is_empty() or absf(float(event.total_mass)-authored_mass)<.01),"actual liberated mass conserves original capstones/rails "+material)
	check(mass>0 and velocity.is_finite() and velocity.length()>0.05,"pieces have real finite mass and transferred momentum")
	check(game.world.target_count==target_count,"farm environment release adds no fake score targets")
	var actual_movement:=false
	var max_move:=0.0
	for tick in 240:
		await physics_frame
		for piece in pieces:
			if is_instance_valid(piece):
				max_move=maxf(max_move,before[piece].distance_to(piece.global_position))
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
	if game.trace.path.is_empty():
		game.trace.path="user://farm-contact-fixture-%d.jsonl"%Time.get_ticks_usec()
		game.trace.start()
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
