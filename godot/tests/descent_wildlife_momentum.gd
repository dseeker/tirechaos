extends SceneTree
# Staged local launches position the tire once and use real body-entered contacts;
# never call the score/impact code directly. Each run starts a fresh stage.
var game: Node3D
var assertions:=0
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok:bool,label:String) -> void:
	assertions+=1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok: failures+=1
func ticks(n:int) -> void:
	for i in n: await physics_frame

func collide(index:int,kind:int,heading:Vector3,offset_fraction:float=0.0,launch_speed:float=14.0,grazing_face:bool=false) -> Dictionary:
	game.practice_mode=true
	game.load_stage(0,true)
	game._select_tire(index)
	await ticks(6)
	var animal: DescentTarget
	for t in game.world.wildlife:
		if t.kind==kind:
			animal=t
			break
	check(is_instance_valid(animal),"target exists "+DescentTarget.KINDS[kind])
	if not is_instance_valid(animal): return {}
	game.power_slider.value=8
	game.launch()
	await ticks(3)
	var radius:float=TireSpec.SPECS[index].radius
	var face:=Vector3(animal.global_basis.z.x,0,animal.global_basis.z.z).normalized()
	if face.z>0.0:face=-face
	if grazing_face: heading=(Vector3.RIGHT.slide(face).normalized()*0.98-face*0.20).normalized()
	var side:=heading.cross(Vector3.UP).normalized()
	var size:Vector3=DescentTarget.ANIMAL_SIZES[kind-3]
	var projected_half_width:float=(absf(side.dot(animal.global_basis.x))*size.x+absf(side.dot(animal.global_basis.z))*size.z)*0.5
	var pos:Vector3=animal.global_position-heading*2.7+side*(projected_half_width+radius*0.7)*offset_fraction
	if grazing_face: pos=animal.global_position+face*(size.z*0.5+radius*0.18)-heading*2.7
	pos.y=game.world.height(pos.x,pos.z)+radius+0.09
	game.tire.global_position=pos
	game.tire.rotation=Vector3(0,-atan2(heading.z,heading.x),0)
	game.tire.linear_velocity=heading*launch_speed
	game.tire.angular_velocity=heading.cross(Vector3.UP)*(launch_speed/radius)
	for i in 80:
		await ticks(1)
		if animal.broken: break
	var label:String=TireSpec.SPECS[index].name+" vs "+DescentTarget.KINDS[kind]
	check(animal.broken and is_instance_valid(animal.ragdoll),label+" actual tire-collider contact")
	if not animal.broken or not is_instance_valid(animal.ragdoll): return {}
	var d:Dictionary=game.last_wildlife_momentum.duplicate()
	check(d.target==animal.target_id,label+" coupled momentum trace")
	check(d.momentum_error<0.002 and d.ragdoll_momentum_error<0.02,label+" momentum conserved and Jolt bone aggregate receives it")
	check(d.energy_after_j<=d.energy_before_j+0.1 and d.separation_speed>0.0,label+" dissipative rebound and separating bodies")
	check(absf(d.separation_speed-d.restitution*d.closing_speed)<0.001,label+" restitution matches closing normal speed")
	check(d.impulse.dot(heading)>0 and (d.animal_after-d.animal_before).dot(heading)>0,label+" animal impulse follows incoming direction")
	check((d.tire_after-d.tire_before).dot(d.impulse)<0,label+" tire receives equal opposing impulse")
	check((d.tire_after as Vector3).slide(d.normal).distance_to((d.tire_before as Vector3).slide(d.normal))<0.0001,label+" real tangential residual retained, no forced restart")
	check(game.tire.linear_velocity.dot(d.normal)<d.tire_before.dot(d.normal),label+" tire physically rebounds/continues with changed velocity")
	var initial_center:Vector3=animal.ragdoll.center_world()
	var ti:Vector3=game.tire.global_position
	var sim_at_hit:float=game.time
	var pose0:Vector3=game.camera.global_position
	check(game.wildlife_orbit.active and Engine.time_scale==WildlifeImpactOrbit.SLOW_FACTOR,label+" four-second unscaled orbit automatically starts")
	await ticks(180)
	var center:Vector3=animal.ragdoll.center_world() if is_instance_valid(animal.ragdoll) else animal.global_position
	d.displacement=(center-initial_center).dot(d.impulse.normalized())
	check(d.displacement>0.03,label+" actual ragdoll center is launched along impulse")
	check(game.tire.global_position.distance_to(ti)>0.05,label+" tire physically keeps moving during orbit")
	check(game.camera.global_position.distance_to(pose0)>0.4,label+" camera moves in real orbit")
	if index==0 and kind==3:
		game._toggle_pause()
		var freeze_elapsed:float=game.wildlife_orbit.elapsed
		var freeze_position:Vector3=game.tire.global_position
		await ticks(15)
		check(is_equal_approx(game.wildlife_orbit.elapsed,freeze_elapsed) and game.tire.global_position.distance_to(freeze_position)<0.002,"pause freezes orbit clock and tire")
		game._toggle_pause()
	for i in 500:
		if not game.wildlife_orbit.active: break
		await ticks(1)
	check(not game.wildlife_orbit.active and is_equal_approx(game.wildlife_orbit.elapsed,4.0),label+" orbit ends after exactly four unscaled seconds")
	check(game.camera.shot==DescentCamera.Shot.CHASE and is_equal_approx(Engine.time_scale,1.0),label+" chase camera and normal speed resume")
	var tire_at_orbit_end:Vector3=game.tire.global_position
	var speed_at_orbit_end:float=game.tire.linear_velocity.length()
	d.orbit_end_speed=speed_at_orbit_end
	check(game.time-sim_at_hit>0.95 and game.time-sim_at_hit<1.6,label+" physical simulation elapsed ~1.2s during 4 real seconds")
	# The removed stand-up clip made the old continuation sample depend on
	# when the animal recovered. Observe actual tire continuation at a fixed
	# independent half-second after orbit, then independently verify downed
	# physics. A genuine later terrain rest must not require forced motion.
	await ticks(60)
	d.downhill_after_orbit=game.tire.global_position.x-tire_at_orbit_end.x
	d.path_after_orbit=game.tire.global_position.distance_to(tire_at_orbit_end)
	d.speed_after_orbit=game.tire.linear_velocity.length()
	for i in 720:
		if is_instance_valid(animal.inert_body):break
		await ticks(1)
	check(animal.knocked_down and not animal.recovered and animal.visible and is_instance_valid(animal.inert_body),label+" persistent fallen physical body")
	print("AFTER ORBIT %s: speed %.2f -> %.2f m/s; downhill delta %.2fm, path %.2fm" % [label,speed_at_orbit_end,d.speed_after_orbit,d.downhill_after_orbit,d.path_after_orbit])
	print("MOMENTUM %s: tire %.1f kg, animal %.1f kg, closing %.2f m/s; impulse %.2f Ns; animal delta-v %.2f m/s; tire normal %.2f -> %.2f m/s; displacement %.3f m" % [label,d.tire_mass,d.animal_mass,d.closing_speed,d.impulse.length(),(d.animal_after-d.animal_before).length(),d.tire_before.dot(d.normal),d.tire_after.dot(d.normal),d.displacement])
	return d

func run() -> void:
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await ticks(6)
	if "--glancing-only" in OS.get_cmdline_user_args():
		var angled:=await collide(1,3,Vector3.RIGHT,0.0,14.0,true)
		check(not angled.is_empty(),"actual angled contact witness")
		if not angled.is_empty():
			check((angled.tire_after as Vector3).slide(angled.normal).length()>1.0,"angled contact retains significant tangential residual")
			check(angled.downhill_after_orbit>0.5 and angled.speed_after_orbit>0.5,"angled impact naturally continues downhill half second after orbit")
		print("Wildlife glancing QA %d assertions, %d failures"%[assertions,failures]);quit(int(failures>0));return
	var standard:=await collide(0,3,Vector3.RIGHT)
	var monster:=await collide(1,3,Vector3.RIGHT)
	# Opposite approach on lighter animal. Actual staged collider response
	# uses a different direction and mass, not a bespoke animal animation.
	var pig:=await collide(0,5,Vector3.LEFT)
	var sheep_light:=await collide(0,6,Vector3.RIGHT)
	var sheep_heavy:=await collide(1,6,Vector3.RIGHT)
	if not sheep_light.is_empty() and not sheep_heavy.is_empty():
		check(sheep_heavy.impulse.length()>sheep_light.impulse.length() and sheep_heavy.displacement>sheep_light.displacement,"heavier tire transfers greater actual sheep impulse and displacement")
	var fox:=await collide(0,8,Vector3(1,0,0.22).normalized(),0.45,17.0)
	var glancing:=await collide(1,3,Vector3.RIGHT,0.0,14.0,true)
	if not fox.is_empty():
		check(fox.animal_mass<standard.animal_mass and fox.displacement>standard.displacement,"lighter fox launched farther in actual physics")
		check(fox.downhill_after_orbit>0.5 and fox.speed_after_orbit>0.5,"tire naturally continues downhill beyond fox orbit")
	if not glancing.is_empty():
		check((glancing.tire_after as Vector3).slide(glancing.normal).length()>1.0,"angled contact retains significant tangential residual")
		check(glancing.downhill_after_orbit>0.5 and glancing.speed_after_orbit>0.5,"angled impact naturally continues downhill after orbit")
	if not standard.is_empty() and not monster.is_empty():
		check(monster.impulse.length()>standard.impulse.length()*1.7,"Monster transfers much more impulse than Standard")
		check((monster.animal_after-monster.animal_before).length()>(standard.animal_after-standard.animal_before).length()*1.7,"heavier tire launches same cow faster")
	if not pig.is_empty() and not standard.is_empty():
		check((pig.animal_after-pig.animal_before).length()>(standard.animal_after-standard.animal_before).length()*1.5,"lighter pig receives greater delta-v at same tire mass")
	print("Wildlife momentum QA %d assertions, %d failures"%[assertions,failures])
	quit(1 if failures>0 else 0)
