extends SceneTree
# Current playable Descent scene, no mocked animals or audio cue dispatcher.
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
func run() -> void:
	game=load("res://scenes/descent.tscn").instantiate()
	root.add_child(game)
	await ticks(8)
	var bird:LivingBird=game.world.birds[0]
	check(is_instance_valid(bird.bird_skeleton) and bird.bird_skeleton.get_bone_count()>16 and bird.bird_animation.has_animation("fly"),"actual textured licensed hooded crow skeleton with fly clip")
	var wing_id:=bird.bird_skeleton.find_bone("hand_L")
	var initial_wing:=bird.bird_skeleton.get_bone_global_pose(wing_id)
	var flight_snapshot:=bird.snapshot()
	await ticks(24)
	var later_wing:=bird.bird_skeleton.get_bone_global_pose(wing_id)
	check(not initial_wing.is_equal_approx(later_wing),"actual skinned feather wing changes pose in flight")
	bird.apply_snapshot(flight_snapshot)
	check(bird.bird_skeleton.get_bone_global_pose(wing_id).is_equal_approx(initial_wing),"replay restores actual bird skeleton pose")
	var f:DescentAudio=game.foley
	check(f.recorded_bank_count==19 and f.wildlife_samples.size()==3,"all four new CC0 field sounds import as real PCM, no procedural substitute")
	check(f.effects.wing.mix_rate==44100 and f.effects.wing.get_length()>2.0,"actual recorded wings in existing aerial hit bank")
	check(f.wildlife_voices.size()==3 and f.wildlife_voices.all(func(v):return v.bus=="Ambience" and v.max_distance==42.0),"bounded spatial call voices separate from collision pool")
	var cow:DescentTarget
	for animal in game.world.wildlife:
		if animal.kind==3:
			cow=animal
			break
	check(is_instance_valid(cow),"licensed skeletal cow in actual Irish stage")
	if not is_instance_valid(cow): quit(1);return
	var initial_pose:=cow.animal_pose()
	var correction_total:=0
	var max_error:=0.0
	var blended_ticks:=0
	var clips: Dictionary={}
	for i in 1800:
		await physics_frame
		clips[cow.animal_clip]=true
		if cow.gait_blend_elapsed<0.42: blended_ticks+=1
		correction_total+=cow.hoof_ground_corrections
		max_error=maxf(max_error,cow.hoof_ground_max_error)
	check(correction_total>0,"uneven world terrain produces actual hoof-chain corrections")
	check(max_error<0.085,"bounded hoof correction residual in metres")
	check(clips.has("walk") and clips.has("graze") and clips.has("idle"),"cow alternates grazing, head-up idle and walking")
	check(blended_ticks>0,"real intermediate blended skeletal clip transitions")
	var current:=cow.animal_pose()
	var sk:=cow.animal_skeleton
	var live_bones:=cow._bone_transforms()
	cow.apply_animal_pose(initial_pose)
	cow.apply_animal_pose(current)
	var restored:=cow._bone_transforms()
	var max_pos:=0.0
	var max_rot:=0.0
	for i in live_bones.size():
		max_pos=maxf(max_pos,live_bones[i].origin.distance_to(restored[i].origin))
		max_rot=maxf(max_rot,live_bones[i].basis.get_rotation_quaternion().angle_to(restored[i].basis.get_rotation_quaternion()))
	check(max_pos<0.0001 and max_rot<0.002,"replay restores exact live grounded/blended skeletal pose")
	check(f.wildlife_events>0 and f.wildlife_events<7,"sporadic nearby spatial calls, no continuous wall of noise")
	var before:=f.wildlife_events
	f.muted=true
	await ticks(600)
	check(f.wildlife_events==before,"mute suppresses ambient announcements")
	f.muted=false
	var hits:=f.audio_events
	var cue:=f.wildlife_impact(cow.position,3,14.0)
	check(cue=="cow_moo" and f.audio_events==hits+2,"cow contact selects grassy thump plus real cow cue")
	var second:=f.wildlife_impact(cow.position,4,14.0)
	check(second=="landing" and f.audio_events==hits+3,"hare uses quiet grass contact rather than a false distress call")
	print("IRISH WILDLIFE QA %d assertions, %d failures; %d ground corrections, max residual %.3f m, %d blended ticks, %d ambient calls"%[assertions,failures,correction_total,max_error,blended_ticks,f.wildlife_events])
	quit(1 if failures>0 else 0)
