class_name CurlingContactSideCamera
extends RefCounted
## Camera-only player-selected view. Real current and previous physical stones
## remain authoritative; never write a body, score, solver, time or event.
var active_id:=0
var target_id:=0
var side_sign:=1.
var approach_heading:=Vector3.RIGHT
var initialized:=false
var eye:=Vector3.ZERO
var focus:=Vector3.ZERO
var fov:=65.
func reset()->void:
	active_id=0;target_id=0;side_sign=1.;approach_heading=Vector3.RIGHT;initialized=false
func _select_pair(actor:RigidBody3D,stones:Array)->void:
	active_id=actor.get_instance_id();target_id=0;initialized=false
	var heading:=Vector3(actor.linear_velocity.x,0,actor.linear_velocity.z)
	if heading.length_squared()<.001:heading=Vector3.RIGHT
	heading=heading.normalized();approach_heading=heading
	var nearest:=INF
	for candidate in stones:
		if not candidate is RigidBody3D or not is_instance_valid(candidate) or candidate==actor or not candidate.visible or candidate.freeze:continue
		var delta:Vector3=candidate.global_position-actor.global_position;delta.y=0.
		# Select a physically present forward approach target, not a score or
		# hit lookup. Retain the same identity through contact and separation.
		if delta.dot(heading)<-.5:continue
		var distance:=delta.length()
		if distance<nearest:nearest=distance;target_id=candidate.get_instance_id()
	if target_id!=0:
		var target:=instance_from_id(target_id) as RigidBody3D
		var middle:Vector3=(actor.global_position+target.global_position)*.5
		# On the central lane use one stable side; near either edge retain the
		# interior-facing side chosen at acquisition.
		var base_side:=approach_heading.cross(Vector3.UP).normalized()
		side_sign=-1. if absf(middle.z)>.35 and middle.z*base_side.z>0. else 1.
func step(cam:Camera3D,actor:RigidBody3D,stones:Array,delta:float)->bool:
	if not is_instance_valid(cam) or not is_instance_valid(actor) or not actor.visible:return false
	if actor.get_instance_id()!=active_id:_select_pair(actor,stones)
	if target_id==0 or not is_instance_id_valid(target_id):return false
	var target:=instance_from_id(target_id) as RigidBody3D
	if not is_instance_valid(target) or not target.visible or target.freeze:return false
	var a:=actor.global_position;var b:=target.global_position
	var between:=Vector3(b.x-a.x,0,b.z-a.z);var separation:=between.length()
	if not a.is_finite() or not b.is_finite() or separation<.001:return false
	var forward:=approach_heading
	var side:=forward.cross(Vector3.UP).normalized()*side_sign
	# Stay on the actual ice-lane side, not below the raised fascia. Start
	# with the rolling actor foreground and ease to the pair as it nears.
	var w:=clampf(1.-(separation-4.5)/7.,0.,1.)
	var wanted_focus:=a+(b-a)*(.5*w);wanted_focus.y=maxf(.17,wanted_focus.y)
	var wanted_eye:=wanted_focus-forward*(.4+1.6*(1.-w))+side*(2.15+.45*(1.-w))
	wanted_eye.x=clampf(wanted_eye.x,-15.5,17.5);wanted_eye.z=clampf(wanted_eye.z,-2.65,2.65)
	wanted_eye.y=1.20+.50*(1.-w)
	var wanted_fov:=clampf(52.+(separation-1.6)*7.,52.,80.)
	var alpha:=1.-exp(-12.*clampf(delta,0.,.10))
	if not initialized:
		eye=cam.global_position;focus=wanted_focus;fov=cam.fov;initialized=true
	eye=eye.lerp(wanted_eye,alpha);focus=focus.lerp(wanted_focus,alpha);fov=lerpf(fov,wanted_fov,alpha)
	# No look-at degeneracy, collision/physics mutation, or forced replay.
	if eye.distance_squared_to(focus)<.01:return false
	cam.global_position=eye;cam.look_at(focus,Vector3.UP);cam.fov=fov
	return true
