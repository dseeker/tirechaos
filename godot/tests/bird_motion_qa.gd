extends SceneTree
# Loaded actual CC0 crow rig and production LivingBird script in the game.
# Flat witness provides only height() so the deterministic path can be isolated
# from millions of terrain vertices; no contact/scoring claims.
class FlightWitness extends Node3D:
	func height(x:float,z:float) -> float:
		return 0.04*x-0.017*z

var passed:=0
var failed:=0
func check(ok:bool,label:String) -> void:
	if ok:
		passed+=1
		print("PASS ",label)
	else:
		failed+=1
		printerr("FAIL ",label)
func _initialize() -> void:
	call_deferred("_run")
func _pose(b:LivingBird) -> Array:
	var result:Array=[]
	for i in b.bird_skeleton.get_bone_count():
		result.append([b.bird_skeleton.get_bone_pose_position(i),b.bird_skeleton.get_bone_pose_rotation(i),b.bird_skeleton.get_bone_pose_scale(i)])
	return result
func _rotation_error(a:Array,b:Array) -> float:
	var error:=0.0
	for i in a.size():
		var qa:Quaternion=a[i][1]
		var qb:Quaternion=b[i][1]
		error=maxf(error,2.0*acos(clampf(absf(qa.dot(qb)),-1.0,1.0)))
	return error
func _position_error(a:Array,b:Array) -> float:
	var error:=0.0
	for i in a.size():
		error=maxf(error,(a[i][0] as Vector3).distance_to(b[i][0]))
	return error
func _old_clip_time(t:float,phase:float,duration:float) -> float:
	var glide:=smoothstep(-0.15,0.45,sin(t*0.75+phase*1.8))
	var cycle:=fposmod(t*2.7+phase*0.18,1.0)
	var extended:=0.12/duration
	return fposmod(extended+wrapf(cycle-extended,-0.5,0.5)*(1.0-glide*0.94),1.0)*duration
func _run() -> void:
	var world:=FlightWitness.new()
	root.add_child(world)
	var bird:=LivingBird.new()
	world.add_child(bird)
	bird.configure("MotionCrow",Vector3.ZERO,0.0,Vector2(12,9),3.0,0,world)
	check(is_instance_valid(bird.bird_animation) and is_instance_valid(bird.bird_skeleton),"actual imported CC0 crow skeletal clip")
	if not is_instance_valid(bird.bird_skeleton):
		quit(1)
		return
	var duration:=bird.bird_animation.get_animation("fly").length
	check(bird.bird_skeleton.get_bone_count()>10 and bird.glide_rotations.size()==bird.bird_skeleton.get_bone_count(),"glide pose cached across real skeleton")
	# The prior time compression crosses its branch cut during a partial
	# glide, not the actual source clip's matching endpoints.
	var cut:float=(0.12/duration+0.5)/2.7
	var dt:=0.0005
	var old0:=_old_clip_time(cut-dt,0.0,duration)
	var old1:=_old_clip_time(cut+dt,0.0,duration)
	bird._seek_bird(old0,0.0)
	var before:=_pose(bird)
	bird._seek_bird(old1,0.0)
	var after:=_pose(bird)
	var old_error:=_rotation_error(before,after)
	bird._animate(cut-dt,0.0)
	before=_pose(bird)
	bird._animate(cut+dt,0.0)
	after=_pose(bird)
	var new_error:=_rotation_error(before,after)
	print("POSE_CUT source_duration=",duration," bones=",before.size()," glide=",bird._glide_weight(cut)," old_clip_jump_s=",absf(old1-old0)," old_max_bone_rad=",old_error," new_max_bone_rad=",new_error)
	check(bird._glide_weight(cut)>0.1 and bird._glide_weight(cut)<0.95 and absf(old1-old0)>0.05 and old_error>0.15,"actual legacy partial-glide pose jerk reproduced")
	check(new_error<0.08 and new_error<old_error*0.25,"continuous blended wing pose across legacy branch cut")
	# Compare the actual imported clip across its true cycle boundary.
	var wrap_time:=1.0/2.7
	bird._animate(wrap_time-dt,0.0)
	before=_pose(bird)
	bird._animate(wrap_time+dt,0.0)
	after=_pose(bird)
	var loop_error:=_rotation_error(before,after)
	print("POSE_LOOP max_bone_rad=",loop_error)
	check(loop_error<0.08,"source clip-loop transition remains continuous")
	# The full-glide blend holds the real extended pose at any flap phase.
	bird._seek_bird(duration*0.2,1.0)
	before=_pose(bird)
	bird._seek_bird(duration*0.7,1.0)
	after=_pose(bird)
	check(_rotation_error(before,after)<0.002 and _position_error(before,after)<0.00001,"full glide holds same articulated pose independently of flap phase")
	bird._seek_bird(duration*0.2,0.0)
	before=_pose(bird)
	bird._seek_bird(duration*0.7,0.0)
	after=_pose(bird)
	check(_rotation_error(before,after)>0.15,"unblended source flap still moves real wings")
	# Replay should restore the actual intermediate bone pose and root.
	bird._animate(cut,0.0)
	var saved:=bird.snapshot()
	var saved_pose:=_pose(bird)
	bird._animate(cut+1.0,0.0)
	bird.apply_snapshot(saved)
	check(bird.transform.is_equal_approx(saved.transform) and is_equal_approx(bird.bird_glide_weight,saved.bird_glide),"replay snapshot restores root and sampled blend")
	check(_rotation_error(saved_pose,_pose(bird))<0.002 and _position_error(saved_pose,_pose(bird))<0.00001,"replay restores actual skeleton pose not merely clip clock")
	var start_position:=bird.position
	var min_bank:=INF
	var max_bank:=-INF
	var path_error:=0.0
	var previous_expected:=start_position
	var velocity_error:=0.0
	for i in range(1,481):
		var time:=float(i)/120.0
		var a:=bird.phase+time*bird.angular_speed
		var x:=bird.anchor.x+bird.orbit.x*cos(a)
		var z:=bird.anchor.z+bird.orbit.y*sin(a)
		var expected:=Vector3(x,world.height(x,z)+bird.altitude+0.65*sin(a*2.0+bird.phase),z)
		bird.step(time,1.0/120.0)
		path_error=maxf(path_error,bird.position.distance_to(expected))
		velocity_error=maxf(velocity_error,bird.velocity.distance_to((expected-previous_expected)*120.0))
		min_bank=minf(min_bank,bird.rotation.x)
		max_bank=maxf(max_bank,bird.rotation.x)
		previous_expected=expected
	print("FLIGHT path_max_m=",path_error," velocity_max_m_s=",velocity_error," bank_min_rad=",min_bank," bank_max_rad=",max_bank)
	check(path_error<0.000001 and velocity_error<0.0001,"unchanged authored deterministic physical flight and velocity")
	check(min_bank>0.01 and max_bank<=LivingBird.MAX_BANK,"curvature-driven roll leans into current actual orbit")
	# Fallback raptor wing articulation uses same continuous glide weight.
	var raptor:=LivingBird.new()
	world.add_child(raptor)
	raptor.configure("MotionRaptor",Vector3(10,0,0),0.0,Vector2(18,12),6.0,2,world)
	var full_glide_time:=PI/(2.0*0.62)
	raptor._animate(full_glide_time,0.0)
	var first_tip:float=raptor.tips[0].rotation.x
	raptor._animate(full_glide_time+0.1,0.0)
	check(not is_instance_valid(raptor.bird_animation) and raptor._glide_weight(full_glide_time)>0.99 and absf(raptor.tips[0].rotation.x-first_tip)<0.08,"raptor fallback retains calm extended gliding articulation")
	bird.recover(Vector3.RIGHT,Vector3(0.5,0.2,0.0))
	bird.step(4.01,0.01)
	check(bird.struck and bird.escaped and bird.bird_glide_weight==0.0 and absf(bird.rotation.x)<0.001,"physical-startle escape returns full flap and removes orbit bank")
	print("LIVING BIRD MOTION QA %d assertions, %d failures"%[passed+failed,failed])
	world.queue_free()
	await process_frame
	quit(1 if failed>0 else 0)
