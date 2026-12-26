extends SceneTree
var game: Node3D
var assertions:=0
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok:bool,label:String) -> void:
	assertions+=1
	if not ok: failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int) -> void:
	for i in n: await physics_frame
func run() -> void:
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await ticks(6)
	var cow: DescentTarget
	for target in game.world.wildlife:
		if target.kind==3:
			cow=target
			break
	check(is_instance_valid(cow) and is_instance_valid(cow.animal_skeleton),"real dairy cow skeleton available")
	if not is_instance_valid(cow): quit(1);return
	game.power_slider.value=8
	game.launch()
	await ticks(3)
	# Staged local approach, actual tire collision and target scoring.
	var dir:=Vector3(1,0,0)
	var pos: Vector3=cow.global_position-dir*2.7
	pos.y=game.world.height(pos.x,pos.z)+0.49
	game.tire.global_position=pos
	game.tire.linear_velocity=dir*14.0
	game.tire.angular_velocity=Vector3(0,0,-28)
	var original_score:int=game.stage_score
	for i in 60:
		await ticks(1)
		if cow.broken: break
	check(cow.broken,"actual tire-body collision scored a cow")
	check(game.stage_score>original_score,"impact awarded points")
	check(is_instance_valid(cow.ragdoll),"impact drives ragdoll not a position tween")
	if not is_instance_valid(cow.ragdoll): quit(1);return
	var rag: WildlifeRagdoll=cow.ragdoll
	check(rag.bodies.size()>=16 and rag.joints.size()>=15,"articulated rigid bodies and cone joints")
	check(rag.initial_impulse.length()>0.0,"nonzero bounded physical impulse transfer")
	var prior_center:=rag.center_world()
	await ticks(12)
	check(prior_center.distance_to(rag.center_world())>0.01,"physics moves ragdoll center")
	var physical: Dictionary=cow.animal_pose()
	check(physical.has("bones") and physical.bones.size()==cow.animal_skeleton.get_bone_count(),"replay captures actual physics bone transforms")
	var finite:=true
	for b in rag.bodies.values():
		finite=finite and b.global_position.is_finite() and b.global_position.distance_to(rag.center_world())<3.6
	check(finite,"constraint chain remains compact and finite")
	print("RAGDOLL anchor error %.4f m; initial impulse %.2f Ns; bodies %d; joints %d" % [rag.constraint_error(),rag.initial_impulse.length(),rag.bodies.size(),rag.joints.size()])
	check(rag.constraint_error()<0.3,"anatomical joint anchors stay connected")
	game._toggle_pause()
	var frozen:=rag.center_world()
	await ticks(12)
	check(rag.frozen and frozen.distance_to(rag.center_world())<0.005,"pause freezes ragdoll physics")
	game._toggle_pause()
	await ticks(8)
	check(not rag.frozen,"resume releases ragdoll")
	await ticks(90)
	if is_instance_valid(cow.ragdoll):
		var spot:=cow.ragdoll.center_world()
		check(spot.y>game.world.height(spot.x,spot.z)-0.25,"ragdoll terrain contact prevents falling through ground")
	for i in 720:
		if is_instance_valid(cow.inert_body): break
		await ticks(1)
	check(cow.knocked_down and not cow.recovered and cow.visible and is_instance_valid(cow.inert_body),"cow remains down as a real passive collider, visibly inert")
	check(not is_instance_valid(cow.ragdoll) and cow.collision_layer==0 and cow.inert_body.collision_layer==2 and cow.inert_body.get_child_count()>=16,"joint bodies compact into actual fallen capsule shapes; scored proxy disabled")
	check(cow.broken,"downed target cannot score twice")
	var end_pose:=cow.animal_pose()
	cow.apply_animal_pose(physical)
	check(cow._bone_transforms()[0].is_equal_approx(physical.bones[0]),"physics replay restores captured root pose")
	cow.apply_animal_pose(end_pose)
	check(cow.animal_pose().has("bones") and cow.animal_pose().bones[0].is_equal_approx(end_pose.bones[0]),"replay restores captured inert bone pose, never standing animation")
	# Independent rig smoke: deterministic impulses on each available species
	# exercise the shared anatomical map, especially lighter hare and fox bodies.
	# This is an artificial rig test, distinct from the real cow collision above.
	var species: Dictionary={}
	for target in game.world.wildlife:
		if target.kind==3 or species.has(target.kind): continue
		species[target.kind]=target
		target.broken=true
		target.collision_layer=0
		target.collision_mask=0
		check(target.begin_impact(Vector3(9,0,2),90.0),"rig activation "+DescentTarget.KINDS[target.kind])
	await ticks(18)
	for target in species.values():
		var stable:=true
		if not is_instance_valid(target.ragdoll): stable=false
		else:
			var center:Vector3=target.ragdoll.center_world()
			for body in target.ragdoll.bodies.values():
				stable=stable and body.global_position.is_finite() and center.distance_to(body.global_position)<3.5
		check(stable,"finite articulated motion "+DescentTarget.KINDS[target.kind])
	await ticks(850)
	for target in species.values():
		check(target.knocked_down and not target.recovered and is_instance_valid(target.inert_body) and not is_instance_valid(target.ragdoll),"non-graphic persistent finite-mass body "+DescentTarget.KINDS[target.kind])
	check(species.size()==5,"all six animal types exercised")
	print("Wildlife ragdoll QA %d assertions, %d failures"%[assertions,failures])
	quit(1 if failures>0 else 0)
