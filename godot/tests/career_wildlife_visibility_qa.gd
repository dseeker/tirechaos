extends SceneTree
## Actual scene camera visibility/occlusion and staged physical animal contacts.
## Prior medals are only a test eligibility fixture; no fabricated hit or score.
const Runtime=preload("res://scripts/career_runtime.gd")
var game:Node3D
var checks:=0
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
	checks+=1
	print(("PASS " if ok else "FAIL ")+msg)
	if not ok:failures+=1
func ticks(n:int)->void:
	for i in n:await physics_frame
func focused()->Array[DescentTarget]:
	var out:Array[DescentTarget]=[]
	for animal in game.world.wildlife:
		if animal.has_meta("career_wildlife_foreground"):out.append(animal)
	return out
func animal_kind(kind:int)->DescentTarget:
	for a in focused():
		if a.kind==kind:return a
	return null
func camera_visible(a:DescentTarget)->bool:
	var size:Vector3=DescentTarget.ANIMAL_SIZES[a.kind-3]
	var mid:=a.to_global(Vector3(0,size.y*.55-.53,0))
	var high:=a.to_global(Vector3(0,size.y-.53,0))
	var low:=a.to_global(Vector3(0,-.53,0))
	if not game.camera.is_position_in_frustum(mid):return false
	var px:float=game.camera.unproject_position(high).distance_to(game.camera.unproject_position(low))
	if px<7:return false
	var q:=PhysicsRayQueryParameters3D.create(game.camera.global_position,mid,1|2|8,[game.tire.get_rid()])
	var hit:Dictionary=game.world.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.collider==a
func approach(target:DescentTarget,speed:float)->void:
	game.slow_enabled=false
	game.power_slider.value=speed;game.aim_slider.value=0.0
	game.launch();await ticks(2)
	var center:=target.global_position
	var p:=center-Vector3.RIGHT*1.65
	var spec:Dictionary=game.effective_spec()
	p.y=CareerLaunchProfile.seated_y(game.world,p.x,p.z,spec,0)
	game.tire.global_position=p
	game.tire.rotation=Vector3.ZERO
	game.tire.linear_velocity=Vector3.RIGHT.slide(game.world.normal_at(p.x,p.z)).normalized()*speed
	game.tire.angular_velocity=Vector3(0,0,-CareerLaunchProfile.launch_spin(speed,spec.radius))
	game.pre_contact_speed=speed;game.pre_contact_dir=game.tire.linear_velocity.normalized()
	for i in 200:
		await physics_frame
		if target.broken or game.state!="RUNNING":break
func next_stage(index:int)->void:
	if game.state=="RUNNING":game._finish("RUN COMPLETE")
	game._cancel_auto_return("fixture stage")
	check(game._career_set_stage(index,Runtime.Progress.Mode.CAREER),"actual eligible stage %d loaded"%index)
	await ticks(5)
func run()->void:
	game=load("res://scenes/descent_next_gen.tscn").instantiate();root.add_child(game)
	await ticks(20)
	var animals:=focused()
	check(animals.size()>=4,"several deliberately visible but separated Irish animal sites")
	var species:Dictionary={}
	var separated:=true
	for a in animals:
		species[a.kind]=true
		check(is_instance_valid(a.animal_skeleton) and is_instance_valid(a.animal_animation) and a.visible and a.collision_layer==2,"actual skinned collision target "+a.target_id)
		for b in animals:
			if a!=b and Vector2(a.position.x,a.position.z).distance_to(Vector2(b.position.x,b.position.z))<4.4:separated=false
	check(separated and species.size()>=4,"sparse varied species across early meadow")
	var seen:Dictionary={}
	var covered:=0
	for h in [-55.0,-28.0,0.0,28.0,55.0]:
		game.aim_slider.value=h
		await ticks(70)
		var names:Array[String]=[]
		for a in animals:
			if camera_visible(a):names.append(a.target_id);seen[a.target_id]=true
		if not names.is_empty():covered+=1
		print("WILDLIFE VISIBLE heading=",h," ids=",names)
	check(covered>=4 and seen.size()>=3,"actual launch camera frusta and scene rays reveal several wildlife across headings")
	check(game.world.birds[0].bird_skeleton!=null and game.world.birds[1].bird_skeleton!=null,"existing actual licensed crow rigs reused as foreground flight crossings")
	check(game.world.birds[0].anchor.distance_to(Vector3(game.world.START,game.world.height(game.world.START,0),0))<15.0,"near foreground bird anchor")
	check(game.foley.wildlife_events>0,"actual spatial wildlife ambient cues triggered near listener")
	# Return normal heading and prove fresh starter target remains playable.
	game.aim_slider.value=0;game.power_slider.value=12;game.slow_enabled=false;game.launch()
	for i in 1600:
		await physics_frame
		if game.career_hits.hits.size()>0 or game.state=="RESULTS":break
	check(game.career_hits.hits.size()>0 and game.stage_score>0,"natural default opening shot still scores real collision")
	game.career.progress.clean_stars.assign([2,2,2,2,0,0]);game.career.progress.clean_scores.assign([1265,2013,2875,3450,0,0])
	await next_stage(0)
	var cow:=animal_kind(3)
	check(is_instance_valid(cow),"foreground cow available for actual contact")
	if is_instance_valid(cow):
		var old:=cow.position
		await approach(cow,9.0)
		check(cow.broken and cow.recovered and cow.visible and cow.startle_time>=0.0 and cow.collision_layer==0,"underpowered real cow tap has visible, non-graphic avoidance, not a static wall or disappearance")
		check(game.career_hits.hits.has(cow.target_id),"resisted contact registered once in genuine hit ledger")
		await ticks(160)
		check(cow.position.distance_to(old)>.25 and cow.visible and cow.collision_layer==0,"actual licensed cow steps away, remains visible, cannot repeat score")
		print("WILDLIFE COW STARTLE distance=",cow.position.distance_to(old)," hits=",game.career_hits.hits.size())
	await next_stage(0)
	game._select_tire(1)
	await ticks(4)
	var hare:=animal_kind(4)
	check(is_instance_valid(hare),"foreground hare available for actual adult bicycle contact")
	if is_instance_valid(hare):
		await approach(hare,10.0)
		check(hare.broken and is_instance_valid(hare.ragdoll) and hare.visible,"light animal actually enters articulated Jolt ragdoll on real contact")
		var m:Dictionary=game.last_wildlife_momentum
		check(m.get("target","")==hare.target_id and float(m.get("momentum_error",999))<.01 and float(m.get("ragdoll_momentum_error",999))<.01,"coupled actual tire/animal momentum and articulated impulse conservation")
		print("WILDLIFE HARE IMPACT ",m)
	await next_stage(1)
	check(focused().size()>=3 and animal_kind(6)!=null and animal_kind(4)!=null,"Highland appropriate sheep/hare and woodland wildlife visible sites")
	await next_stage(2)
	check(focused().size()>=1 and animal_kind(3)==null,"Dolomite low slope wildlife, no inappropriate dairy cows")
	await next_stage(4)
	var alpine:=focused()
	check(alpine.size()>=1 and alpine.all(func(a):return not game.world.in_lake(a.position.x,a.position.z) and game.world.surface_kind(a.position.x,a.position.z)!="ICE"),"Swiss hare and lower meadow habitat away from actual water/ice")
	print("CAREER WILDLIFE VISIBILITY QA %d assertions, %d failures"%[checks,failures])
	quit(1 if failures>0 else 0)
