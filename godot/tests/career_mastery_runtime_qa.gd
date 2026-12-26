extends SceneTree
# Progression prerequisites are explicitly seeded via the pure state machine,
# not claimed as a six-stage physical clear. Each ability test thereafter
# uses the ACTUAL next-gen scene, launch, rigid bodies, contact/field physics,
# replay state and runtime eligibility; no injected score or direct damage.
const Runtime=preload("res://scripts/career_runtime.gd")
const Progress=Runtime.Progress
var game:Node3D
var assertions:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	assertions+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func seed_mastery(p:CareerProgress)->void:
	for stage in 6:
		var a:=p.begin_attempt(stage,"child_bike",Progress.Mode.CAREER)
		p.finish_attempt(a.serial,ceili(Progress.target_for(stage)*1.15),true,"RUN COMPLETE",CareerHitLedger.hit_goal_for(stage))
	for stage in 6:
		var a:=p.begin_attempt(stage,"mini_car",Progress.Mode.MASTERY)
		p.finish_attempt(a.serial,ceili(Progress.target_for(stage)*1.15),true,"RUN COMPLETE",CareerHitLedger.hit_goal_for(stage))
func close_run()->void:
	if game.state=="RUNNING":game._finish("RUN COMPLETE")
func staged(choice:int,biome:int=0,mode:int=Progress.Mode.MASTERY,tire_index:int=4)->void:
	close_run()
	check(game._career_set_stage(biome,mode),"load earned "+Progress.STAGE_NAMES[biome]+" / "+Runtime.MODES[mode])
	await ticks(3)
	game._select_tire(tire_index)
	check(game._career_equip(choice),"equip "+Runtime.CHOICE_LABELS[choice])
	game.power_slider.value=14
	game.launch()
	await ticks(2)
	check(game.state=="RUNNING" and game.career.progress.active_attempt.ability==Runtime.CHOICE_IDS[choice],"verified live launch "+Runtime.CHOICE_LABELS[choice])
func target(kind:int)->DescentTarget:
	for t in game.world.targets.get_children():
		if t.kind==kind and not t.broken:return t
	return null
func approach(actor:RigidBody3D,t:DescentTarget,speed:float=12.0)->void:
	var radius:float=game.effective_spec().radius
	var p:Vector3=t.global_position-Vector3.RIGHT*2.7
	p.y=game.world.height(p.x,p.z)+radius+0.07
	actor.global_position=p
	actor.rotation=Vector3.ZERO
	actor.linear_velocity=Vector3.RIGHT*speed
	actor.angular_velocity=Vector3(0,0,-speed/radius)
func run()->void:
	game=load("res://scenes/descent_next_gen.tscn").instantiate()
	root.add_child(game)
	await ticks(5)
	check(game.next_gen_career and game.career_equip_menu.item_count==12,"real next-gen scene and one-slot equip picker")
	check(game.campaign_powerups.stock.is_empty() and not game._career_equip(1),"fresh clean profile cannot equip or receive stock")
	check(not game._career_set_stage(0,Progress.Mode.MASTERY),"fresh mastery route locked")
	seed_mastery(game.career.progress)
	check(game.career.progress.mastery_unlocked() and game.career.progress.earned_abilities()==Progress.ABILITY_IDS,"explicit fixture has earned all ten abilities via state machine")
	# Clean mode stays powerless even for a proved mastery profile/car.
	check(game._career_set_stage(0,Progress.Mode.CAREER),"post-mastery clean replay exists")
	game._select_tire(4)
	check(not game._career_equip(1) and not game._career_equip(11),"clean car remains ineligible for timed or legacy variant power")
	game.campaign_powerups.stock[CampaignPowerups.Power.SLOW]=1
	game.campaign_powerups.selected=CampaignPowerups.Power.SLOW
	game.tire_index=TireSpec.Type.ROCKET # deliberately probe old enum bypass
	game.launch()
	await ticks(2)
	check(game.special_effect_type()==-1 and not game.powers.boost(game),"legacy index cannot activate clean career rocket")
	check(game.campaign_powerups.stock.is_empty(),"verified clean launch strips forged legacy stock")
	game.campaign_powerups.selected=CampaignPowerups.Power.SLOW
	game.campaign_powerups.stock[CampaignPowerups.Power.SLOW]=1
	check(not game.campaign_powerups.activate(game) and game.campaign_powerups.slow_remaining==0,"forged stock/old direct activation cannot slow clean physics")
	close_run()
	check(game.career.last_result.attempt.ability=="" and not game.career.last_result.ability_used,"clean result records unpowered snapshot only")
	game.tire_index=0
	check(game._career_set_stage(0,Progress.Mode.PRACTICE),"mastery-enabled practice may load earned stage")
	game._select_tire(3)
	check(not game._career_equip(1) and not game._career_equip(11),"motorcycle remains clean physical base even in practice")
	game._select_tire(4)
	var records_before:Dictionary=game.career.progress.records.duplicate(true)
	var clean_before:Array=game.career.progress.clean_stars.duplicate()
	var mastery_before:Array=game.career.progress.mastery_stars.duplicate()
	# Size tests confirm actual geometry including bead and annular inertia.
	await staged(3)
	var base:Dictionary=game.base_tire_spec()
	var shape: CylinderShape3D=game.tire.get_child(0).shape
	var grown:Dictionary=game.effective_spec()
	check(is_equal_approx(shape.radius,float(base.radius)*1.65) and is_equal_approx(shape.height,float(base.width)*1.65),"grow mutator changes real collider")
	check(is_equal_approx(grown.bead_radius,float(base.bead_radius)*1.65) and is_equal_approx(grown.sidewall,float(base.sidewall)*1.65),"grown real bead and wall dimensions")
	check(is_equal_approx(game.tire.mass,float(base.mass)*pow(1.65,3)) and game.tire.inertia.is_equal_approx(Runtime.ring_inertia(grown)),"actual scaled mass and annular inertia")
	check(game.tire_visual.mesh.get_aabb().size.x>float(base.radius)*2.8 and is_equal_approx(game.tire.deformation.bead_radius,grown.bead_radius),"real hollow scaled career mesh and bead contact deformation")
	check(not game._career_equip(1) and not game.career.choose_equip(11),"active run cannot stack another equip")
	close_run()
	check(game.career.last_result.attempt.ability=="size_mutator" and game.career.last_result.ability_used and game.career.last_result.equip_choice==3,"grow identity and actual use in terminal record")
	game.advance()
	await ticks(3)
	check(not game.campaign_powerups.available(CampaignPowerups.Power.GROW) and not game.career.choose_equip(4),"ordinary retry does not refill or switch size charge")
	game.campaign_powerups.stock[CampaignPowerups.Power.GROW]=1
	game.campaign_powerups.selected=CampaignPowerups.Power.GROW
	game.launch()
	await ticks(2)
	check(is_equal_approx(game.tire.mass,float(base.mass)) and game.campaign_powerups.scale_factor==1.0,"spent-stage latch rejects direct refill on retry")
	close_run()
	check(not game.career.last_result.ability_used and game.career.last_result.attempt.ability=="size_mutator","spent equip remains recorded as equipped but not used")
	await staged(4)
	var shrunk:Dictionary=game.effective_spec()
	check(is_equal_approx(game.tire.mass,float(base.mass)*pow(.62,3)) and game.tire.inertia.is_equal_approx(Runtime.ring_inertia(shrunk)),"shrink changes real mass and inertia")
	check(is_equal_approx(game.tire.deformation.bead_radius,shrunk.bead_radius),"shrink bead and deformer match")
	# Cluster actual secondary body contact and base-mass threshold.
	await staged(5)
	check(game.campaign_powerups.cluster.size()==2,"cluster launches two real companions")
	var companion:RigidBody3D=game.campaign_powerups.cluster[0]
	check(is_equal_approx(companion.mass,game.tire.mass) and companion.inertia.is_equal_approx(game.tire.inertia),"companion physical base mass and annular inertia")
	var t:=target(1)
	approach(companion,t)
	for i in 100:
		await ticks(1)
		if t.broken:break
	check(t.broken and game.stage_score>0,"actual cluster body impacts prop and scores")
	check(not game.last_career_prop_impact.is_empty() and game.last_career_prop_impact.source_actor==str(companion.name) and game.last_career_prop_impact.momentum_error_ns<.01,"companion finite-mass budget applied to actual secondary contact")
	# The real dairy cow has a 680 kg mass and a transferred impulse yield
	# of 190.4 Ns. The earlier 14 m/s mini-car approach transfers only
	# about 142 Ns: it should startle, not activate a ragdoll. Then stage
	# a faster physical second collision, keeping the finite mass budget.
	var cow:=target(3)
	approach(companion,cow,14.0)
	for i in 100:
		await ticks(1)
		if game.career_hits.hits.has(cow.target_id):break
	check(game.career_hits.hits.has(cow.target_id) and cow.recovered and not is_instance_valid(cow.ragdoll) and cow.visible,"low impulse real companion contact scores and startles large cow without ragdoll")
	# Weak contacts intentionally clear their physical scoring proxy. Use
	# a different intact animal, not the already cleared/recovered body.
	var weak_id:String=cow.target_id
	cow=target(3)
	check(is_instance_valid(cow) and cow.target_id!=weak_id,"separate intact large animal for above-yield contact")
	approach(companion,cow,26.0)
	for i in 100:
		await ticks(1)
		if cow.broken:break
	check(cow.broken and is_instance_valid(cow.ragdoll),"above-yield actual cluster companion contact activates articulated cow")
	check(game.career_hits.hits.has(cow.target_id) and game.career_hits.hits.has(weak_id),"distinct genuine animal contacts retain both hit identities")
	var coupled:Dictionary=game.last_wildlife_momentum
	check(not coupled.is_empty() and coupled.get("source_actor","")==str(companion.name) and is_equal_approx(coupled.tire_mass,companion.mass) and coupled.momentum_error<.01 and coupled.ragdoll_momentum_error<.01,"secondary tire/cow equal-opposite physical momentum budget")
	check(not game.wildlife_orbit.active,"secondary collision does not hijack primary chase camera")
	# Isolate earned Time Slow from independent automatic cinematic slow;
	# those effects are tested separately and intentionally compose by minimum.
	var was_slow:bool=game.slow_enabled
	game.slow_enabled=false
	await staged(1)
	check(game._activate_selected_ability(),"Q activates earned Time Slow")
	await ticks(30)
	check(is_equal_approx(Engine.time_scale,.35),"engine physics time scale changes")
	for i in 900:
		await ticks(1)
		if game.campaign_powerups.slow_remaining<=0:break
	check(is_equal_approx(game.campaign_powerups.slow_elapsed,5.0) and is_equal_approx(Engine.time_scale,1.0),"exact five unscaled seconds, normal time restored")
	check(not game._activate_selected_ability(),"one timed charge per stage")
	game.slow_enabled=was_slow
	# Real moving magnet forces.
	await staged(6)
	var loose:RigidBody3D=game.campaign_powerups.magnetic_props[0]
	var pos:Vector3=loose.global_position-Vector3.RIGHT*4
	pos.y=game.world.height(pos.x,pos.z)+game.effective_spec().radius+0.05
	game.tire.global_position=pos
	game.tire.linear_velocity=Vector3.ZERO
	game.tire.angular_velocity=Vector3.ZERO
	var initial:Vector3=loose.global_position
	check(game._activate_selected_ability(),"Q activates earned magnet")
	await ticks(35)
	check(game.campaign_powerups.magnet_seen.has(loose.get_instance_id()) and (loose.global_position-initial).dot((pos-initial).normalized())>.05,"real loose body physically moves under magnetic force")
	check(not game._activate_selected_ability(),"magnet stock cannot be reused")
	# Swept collision exception preserves actual physical contact after phase.
	await staged(2)
	t=target(1)
	var center:Vector3=t.global_position
	approach(game.tire,t)
	for i in 110:
		await ticks(1)
		if not game.campaign_powerups.ghost_armed and not is_instance_valid(game.campaign_powerups.ghost_passed):break
	check(not game.campaign_powerups.ghost_armed and not t.broken and game.tire.global_position.x>center.x,"ghost phases exactly one actual obstacle without score")
	check(game.tire.get_collision_exceptions().is_empty(),"solid collisions restored")
	approach(game.tire,t)
	for i in 100:
		await ticks(1)
		if t.broken:break
	check(t.broken,"next encounter physically collides normally")
	# Existing special mechanics run through the equipped effect, not base ID.
	await staged(7,5)
	await ticks(10)
	var expected_friction:float=game.base_tire_spec().friction*.16
	check(game.surface_name=="ICE" and is_equal_approx(game.tire.physics_material_override.friction,expected_friction) and expected_friction<game.base_tire_spec().friction*game.world.traction(game.tire.position.x,game.tire.position.z),"ice variant changes real contact friction on ice")
	check(is_equal_approx(game.tire.linear_damp,.018) and game.career.selected_id=="mini_car","ice low drag with same real base car")
	# Combustion follows simulation time, independent of automatic slow motion.
	game.slow_enabled=false
	await staged(8)
	t=target(0)
	approach(game.tire,t)
	for i in 100:
		await ticks(1)
		if t.broken:break
	check(t.broken and game.powers.ignition_count>0,"flaming physically strikes wood and starts burning fragments")
	for i in 900:
		if game.powers.burning.is_empty() or game.state!="RUNNING":break
		await ticks(1)
	check(game.powers.burning.is_empty() and game.world.debris.get_children().any(func(b):return not b.visible and b.collision_layer==0 and b.collision_mask==0),"burned fragments extinguish and lose collision")
	game.slow_enabled=was_slow
	await staged(9)
	t=target(1)
	var before_mass:float=game.tire.mass
	var before_inertia:Vector3=game.tire.inertia
	approach(game.tire,t)
	for i in 100:
		await ticks(1)
		if t.broken:break
	check(t.broken and game.tire.mass>before_mass and game.powers.scraps.size()>0,"sticky physical collision adds solver mass and visible scrap")
	check(game.tire.inertia.z>before_inertia.z,"sticky payload changes annular inertia")
	var capture:Dictionary=game.last_career_prop_impact
	check(not capture.is_empty() and is_equal_approx(capture.initial_tire_mass_kg,before_mass) and capture.captured_payload_kg>0.0 and capture.post_translation_j<=capture.original_translation_j+.001 and capture.momentum_error_ns<.01,"sticky mass capture and subsequent debris handoff conserve incoming momentum without free translation energy")
	await staged(10)
	var q:=Vector3(6,0,12)
	q.y=game.world.height(q.x,q.z)+4
	game.tire.position=q
	game.tire.linear_velocity=Vector3(4,-8,0)
	for i in 180:
		await ticks(1)
		if game.powers.springs>0:break
	check(game.powers.springs>0,"spring real falling terrain contact adds rebound impulse")
	await staged(11,0,Progress.Mode.PRACTICE)
	check(not game._activate_selected_ability() and game.powers.boost_left,"rocket denied on ground")
	q=Vector3(9,0,12)
	q.y=game.world.height(q.x,q.z)+4
	game.tire.position=q
	game.tire.linear_velocity=Vector3(4,-1,0)
	await ticks(3)
	var before:Vector3=game.tire.linear_velocity
	check(game._activate_selected_ability(),"earned rocket boost allowed airborne in practice")
	await ticks(2)
	check(game.tire.linear_velocity.x>before.x+7 and not game.powers.boost_left,"actual one-use rocket impulse increases speed")
	check(not game._activate_selected_ability(),"rocket cannot be reused")
	var before_practice:Dictionary=game.career.progress.records.duplicate(true)
	close_run()
	check(game.career.last_result.attempt.mode==Progress.Mode.PRACTICE and not game.career.last_result.recorded and game.career.progress.records==before_practice,"practice powered run never records progress")
	check(game.career.progress.clean_stars==clean_before and game.career.progress.mastery_stars==mastery_before,"staged low-score mastery/practice tests preserve best medals")
	check(game.career.progress.records!=records_before,"completed real mastery runs recorded separately")
	check(game.career.progress.records.keys().all(func(k):return str(k).begins_with("clean:") or str(k).begins_with("mastery:")),"no cross-mode/practice key contamination")
	print("CAREER MASTERY QA %d assertions, %d failures"%[assertions,failures])
	quit(1 if failures>0 else 0)
