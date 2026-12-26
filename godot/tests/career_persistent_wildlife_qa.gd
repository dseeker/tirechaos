extends SceneTree
## Test eligibility only. Stage-local staged tire approaches use actual Jolt
## body-entered contacts; no calls to score, break or downed-body helpers.
var g:Node3D
var checks:=0;var bad:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1;bad+=int(not ok);print("PASS " if ok else "FAIL ",msg)
func ticks(n:int)->void:
	for i in n:await physics_frame
func find_kind(kind:int)->DescentTarget:
	for a in g.world.wildlife:
		if a.kind==kind and a.has_meta("career_wildlife_foreground"):return a
	for a in g.world.wildlife:
		if a.kind==kind:return a
	return null
func stage(index:int)->void:
	g._cancel_auto_return("wildlife fixture reload")
	g.load_stage(0,true);await ticks(6)
	g._select_tire(index);await ticks(5)
	g.slow_enabled=false
	check(g.career.selected_id==CareerProgress.TIRE_IDS[index],"selected real eligible tire "+CareerProgress.TIRE_IDS[index])
func approach(a:DescentTarget,speed:float)->void:
	g.power_slider.value=speed;g.aim_slider.value=0.0;g.launch();await ticks(2)
	var p:=a.global_position-Vector3.RIGHT*2.35
	var spec:Dictionary=g.effective_spec();p.y=CareerLaunchProfile.seated_y(g.world,p.x,p.z,spec,0)
	var direction:Vector3=Vector3.RIGHT.slide(g.world.normal_at(p.x,p.z)).normalized()
	g.tire.global_position=p;g.tire.rotation=Vector3.ZERO;g.tire.linear_velocity=direction*speed;g.tire.angular_velocity=direction.cross(Vector3.UP)*speed/spec.radius
	for i in 240:
		await physics_frame
		if a.broken or g.state!="RUNNING":break
func hit(kind:int,tire_index:int,speed:float)->Dictionary:
	await stage(tire_index)
	var a:=find_kind(kind)
	check(is_instance_valid(a),"actual animal available: "+str(kind))
	if not is_instance_valid(a):return {}
	await approach(a,speed)
	check(a.broken and a.knocked_down and not a.recovered and is_instance_valid(a.ragdoll),"actual strong contact creates articulated inert transition "+a.target_id)
	if not is_instance_valid(a.ragdoll):return {}
	var witness:Dictionary=g.last_wildlife_momentum.duplicate();var origin:Vector3=a.ragdoll.center_world();var initial:Vector3=witness.animal_after
	check(witness.target==a.target_id and float(witness.momentum_error)<.02 and float(witness.ragdoll_momentum_error)<.03 and witness.energy_after_j<=witness.energy_before_j,"finite opposed tire/animal momentum and kinetic energy on physical hit")
	check(witness.contact_evidence=="solver_manifold" and witness.solver_impulse_ns>0.0 and witness.initial_torque.is_finite(),"actual Jolt manifold normal and solver impulse captured, bounded tumbler torque")
	check(witness.local_impulse_energy_j<=witness.internal_energy_budget_j+.001,"bounded local articulated internal energy")
	await ticks(70)
	var center:Vector3=a.ragdoll.center_world() if is_instance_valid(a.ragdoll) else a.inert_body.global_position
	var displacement:float=(center-origin).dot(witness.impulse.normalized())
	check(displacement>.04 and Vector2(center.x-origin.x,center.z-origin.z).length()>.04 and initial.length()>.28,"real horizontal physical displacement follows finite hit (not in-place drop)")
	print("PERSISTENT WILDLIFE HIT ",a.target_id," tirekg=",witness.tire_mass," animalkg=",witness.animal_mass," Ns=",witness.impulse.length()," actual solver Ns=",witness.solver_impulse_ns," initial v=",initial," displacement=",displacement," evidence=",witness.contact_evidence," torque=",witness.initial_torque)
	for i in 1000:
		if is_instance_valid(a.inert_body):break
		await physics_frame
	check(a.knocked_down and not a.recovered and a.visible and is_instance_valid(a.inert_body) and not is_instance_valid(a.ragdoll),"same animal remains down; actual bone collider compound retained")
	if not is_instance_valid(a.inert_body):return {}
	check(a.inert_body.mass==a.physical_animal_mass() and a.inert_body.collision_layer==2 and (a.inert_body.collision_mask&4)!=0 and a.inert_body.get_child_count()>=8 and a.collision_layer==0,"finite mass, actual capsule shapes, physical tire mask, scored proxy disabled")
	check(a.animal_pose().has("bones"),"replay retains exact inert bone pose")
	var pose:=a._bone_transforms();await ticks(60)
	var later:=a._bone_transforms();var still:=pose.size()==later.size()
	for i in mini(pose.size(),later.size()):still=still and pose[i].is_equal_approx(later[i])
	check(still and a.knocked_down and not a.recovered,"persistent posture does not blend into a standing clip")
	return {"animal":a,"impulse":witness.impulse.length(),"displacement":displacement,"velocity":initial.length()}
func run()->void:
	g=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(g);await ticks(14)
	g.career.progress.clean_stars.assign([2,2,2,2,0,0]);g.career.progress.clean_scores.assign([1265,2013,2875,3450,0,0])
	await stage(0);var weak:=find_kind(6)
	check(is_instance_valid(weak),"sheep present for genuine underpowered child-bike hit")
	if is_instance_valid(weak):
		await approach(weak,9.0)
		check(weak.broken and weak.recovered and not weak.knocked_down and weak.visible and not is_instance_valid(weak.inert_body),"underpowered child tire startles sheep rather than dropping it in place")
	var light:=await hit(6,3,14.0)
	var heavy:=await hit(6,4,14.0)
	if not light.is_empty() and not heavy.is_empty():check(heavy.impulse>light.impulse and heavy.velocity>light.velocity and heavy.displacement>light.displacement,"heavier real car tire transfers more impulse and throws same sheep farther")
	if not heavy.is_empty():
		var a:DescentTarget=heavy.animal;var body:RigidBody3D=a.inert_body;var old_id:=body.get_instance_id();var target_id:=a.target_id;var first_score:int=g.stage_score;var hits:int=g.career_hits.hits.size()
		# Fixture boundary approach uses genuine game out-of-map detection,
		# never invokes the finish/score/reset handler directly.
		if g.state=="RUNNING":
			var bounds:Array=g.world.physical_bounds();g.tire.global_position=Vector3(float(bounds[1])+20,g.tire.global_position.y,0)
		for i in 1000:
			if g.state=="READY":break
			await physics_frame
		check(g.state=="READY" and a.knocked_down and is_instance_valid(a.inert_body) and a.inert_body.get_instance_id()==old_id,"actual next READY keeps same fallen body, stage score and hit identity")
		if g.state=="READY":
			check(g.stage_score>=first_score and g.career_hits.hits.size()>=hits and g.career_hits.hits.has(target_id),"encounter ledger persists across actual throw reset")
			g.power_slider.value=8.0;g.launch();await ticks(2)
			var second_score:int=g.stage_score;var second_hits:int=g.career_hits.hits.size();var contact={"seen":false}
			g.tire.body_entered.connect(func(other:Node):
				if other==body:contact.seen=true)
			var center:Vector3=body.global_position
			var p:=center-Vector3.RIGHT*1.6;var spec:Dictionary=g.effective_spec();p.y=CareerLaunchProfile.seated_y(g.world,p.x,p.z,spec,0)
			g.tire.global_position=p;g.tire.rotation=Vector3.ZERO;g.tire.linear_velocity=Vector3.RIGHT*8.0;g.tire.angular_velocity=Vector3(0,0,-8.0/spec.radius)
			for i in 240:
				await physics_frame
				if contact.seen:break
			check(contact.seen,"subsequent real tire-body solver contact with persistent downed animal")
			check(a.knocked_down and not a.recovered and a.broken and g.stage_score==second_score and g.career_hits.hits.size()==second_hits,"later physical contact awards no duplicate score or unique hit")
			print("PERSISTENT WILDLIFE SECOND CONTACT ",contact.seen," target=",target_id," score=",g.stage_score," hits=",g.career_hits.hits.size())
		g._cancel_auto_return("fixture stage restart");g.load_stage(0,true);await ticks(8)
		var fresh:=find_kind(6)
		check(is_instance_valid(fresh) and fresh.target_id==target_id and not fresh.knocked_down and not fresh.broken and not is_instance_valid(fresh.inert_body) and fresh.collision_layer==2,"full actual map restart creates fresh living target, removes fallen state")
	print("CAREER PERSISTENT WILDLIFE QA %d assertions, %d failures"%[checks,bad]);quit(int(bad>0))
