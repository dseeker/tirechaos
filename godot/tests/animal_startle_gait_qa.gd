extends SceneTree
# Actual production DescentTarget + licensed imported rigs in an isolated
# flat terrain witness. No whole-stage rendering or collision solve required.
class FarmWitness extends MountainWorld:
	var block_at:=INF
	func height(_x:float,_z:float) -> float: return 0.0
	func normal_at(_x:float,_z:float) -> Vector3: return Vector3.UP
	func outside_map(p:Vector3) -> bool: return p.x>block_at
	func in_lake(_x:float,_z:float) -> bool: return false

var passes:=0
var failures:=0
func check(ok:bool,label:String) -> void:
	if ok:
		passes+=1
		print("PASS ",label)
	else:
		failures+=1
		printerr("FAIL ",label)
func _initialize() -> void: call_deferred("_run")

func _case(species:int,block_at:float=INF) -> Dictionary:
	var world:=FarmWitness.new()
	world.block_at=block_at
	root.add_child(world)
	var targets:=Node3D.new()
	world.add_child(targets)
	var target:Variant=DescentTarget.new()
	target.target_id="startle-gait-%d"%species
	target.kind=species
	target.position=Vector3(0,0.53,0)
	targets.add_child(target)
	var clip:String=DescentTarget.ANIMAL_MOVE[species-3]
	var stride:float=[0.78,0.26,0.52,0.42,0.53,0.36][species-3]
	if not is_instance_valid(target.animal_animation) or not is_instance_valid(target.animal_skeleton) or not target.animal_animation.has_animation(clip):
		check(false,DescentTarget.ANIMAL_MODELS[species-3]+" actual rig/clip loads")
		world.free()
		return {}
	check(target.animal_skeleton.get_bone_count()>10,DescentTarget.ANIMAL_MODELS[species-3]+" actual articulated rig has walk clip")
	var duration:float=target.animal_animation.get_animation(clip).length
	var initial:Vector3=target.position
	# Simulate a weak-contact reaction from a stationary grazing animal.
	target.gait_last_time=0.0
	target.gait_animation_time=0.0
	target.gait_velocity=Vector3.ZERO
	target.startle_from_contact(Vector3.RIGHT,25.0)
	var distance:float=target.startle_distance
	var dt:=1.0/120.0
	var max_path_error:=0.0
	var max_clock_error:=0.0
	var elapsed:=0.0
	var expected_pos:Vector3=initial
	var total_clock:=0.0
	var expected_clock:=0.0
	var old_clock:=0.0
	var stopped_ticks:=0
	var stopped_clock:=0.0
	var moving_ticks:=0
	var prior_clip: String=target.animal_clip
	var prior:=initial
	var witness:int=target.animal_skeleton.find_bone("front_hoof_L")
	if witness<0: witness=2
	var first_pose:Transform3D=target.animal_skeleton.get_bone_global_pose(witness)
	var moving_pose:=false
	for i in range(1,116):
		# Do not exercise the separate post-reactive ordinary grazing path,
		# since it is deliberately not changed by this patch.
		if target.startle_time<0.0: break
		elapsed+=dt
		var candidate:=initial+Vector3.RIGHT*distance*smoothstep(0.0,0.95,elapsed)
		if candidate.x<=block_at:
			expected_pos=Vector3(candidate.x,0.53,0)
		target.graze(float(i)*dt)
		var now:Vector3=target.position
		max_path_error=maxf(max_path_error,now.distance_to(expected_pos))
		var moved:=now.distance_to(prior)
		if target.animal_clip==clip and target.animal_clip==prior_clip:
			var delta:=fposmod(target.clip_time-old_clock,duration)
			var expected_delta:=clampf(moved/dt*duration/stride,0.0,1.85)*dt
			max_clock_error=maxf(max_clock_error,absf(delta-expected_delta))
			total_clock+=delta
			expected_clock+=expected_delta
			if moved<0.000001:
				stopped_ticks+=1
				stopped_clock+=delta
			else:
				moving_ticks+=1
				moving_pose=moving_pose or not target.animal_skeleton.get_bone_global_pose(witness).is_equal_approx(first_pose)
		old_clock=target.clip_time
		prior_clip=target.animal_clip
		prior=now
	var id:String=DescentTarget.ANIMAL_MODELS[species-3]
	print("STARTLE_GAIT ",id," block_at=",block_at," distance_m=",target.position.distance_to(initial)," source_clip_s=",duration," sampled_clip_s=",total_clock," expected_clip_s=",expected_clock," clock_error_s=",max_clock_error," stopped_ticks=",stopped_ticks," stopped_clock_s=",stopped_clock," path_error_m=",max_path_error)
	check(max_path_error<0.00001,id+" existing authored avoidance trajectory unchanged")
	check(max_clock_error<0.00003 and absf(total_clock-expected_clock)<0.0001,id+" actual clip clock follows measured traveled distance")
	check(moving_ticks>0 and moving_pose,id+" actual articulated pose moves during avoidance")
	if is_finite(block_at):
		check(stopped_ticks>=20 and stopped_clock<0.00001,id+" blocked avoidance stops advancing walk cycle")
	else:
		check(total_clock>0.4 and is_equal_approx(target.position.x,distance),id+" complete step uses calibrated stride rather than slow idle rate")
	check(target.broken and target.recovered and not target.knocked_down and target.collision_layer==0 and target.collision_mask==0 and target.gait_velocity.is_zero_approx(),id+" previous weak-contact physical and scoring proxy state untouched")
	world.free()
	return {"sampled":total_clock,"expected":expected_clock}

func _run() -> void:
	for species in range(3,9): _case(species)
	_case(3,0.20)
	await process_frame
	print("ANIMAL STARTLE GAIT QA %d assertions, %d failures"%[passes+failures,failures])
	quit(1 if failures>0 else 0)
