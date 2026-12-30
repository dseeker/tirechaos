extends RigidBody3D
## Read-only witness from the actual Jolt primary tire solver manifold.
## Inherits ordinary built-in integration; no state writes, custom forces,
## impulses, velocities, collider changes, score or visual scene mutation.
const MAX_AGE:=4
const CAP:=32
var previous_velocity:=Vector3.ZERO
var previous_angular:=Vector3.ZERO
var witnesses:Dictionary={}
func prime_readback(v:Vector3,w:Vector3)->void:
	# Copies the already authored real source launch velocity only.
	previous_velocity=v;previous_angular=w;witnesses.clear()
func _integrate_forces(state:PhysicsDirectBodyState3D)->void:
	var frame:=Engine.get_physics_frames()
	for key in witnesses.keys():
		var old:Array=witnesses[key]
		while not old.is_empty() and frame-int(old[0].frame)>MAX_AGE:old.pop_front()
		if old.is_empty():witnesses.erase(key)
		else:witnesses[key]=old
	var center:=state.transform.origin
	for i in state.get_contact_count():
		var body:=state.get_contact_collider_object(i)
		if not is_instance_valid(body) or not body is RigidBody3D or not body.has_meta("prop_kind"):continue
		var point:=state.get_contact_local_position(i) # actual world point per Godot direct body state
		var normal:=state.get_contact_local_normal(i)
		var impulse:=state.get_contact_impulse(i)
		if not point.is_finite() or not normal.is_finite() or not impulse.is_finite() or not previous_velocity.is_finite() or not previous_angular.is_finite():continue
		var offset:=point-center
		if normal.length_squared()<.01 or offset.length_squared()<.000001:continue
		normal=normal.normalized()
		if normal.dot(offset)<0.:normal=-normal
		var j:=absf(impulse.dot(normal))
		if j<=.00001:continue
		var id:int=body.get_instance_id()
		if not witnesses.has(id) and witnesses.size()>=CAP:continue
		var entries:Array=witnesses.get(id,[])
		var row:Dictionary={"frame":frame,"source":"PhysicsDirectBodyState3D.get_contact_impulse","point":point,"normal":normal,"actual_solver_impulse":impulse,"normal_impulse_ns":j,"incoming":previous_velocity,"previous_angular":previous_angular,"solver_after":state.linear_velocity,"normal_approach_mps":maxf(0.,(previous_velocity+previous_angular.cross(offset)).dot(normal))}
		if entries.is_empty() or int(entries[-1].frame)!=frame:entries.append(row)
		elif j>float(entries[-1].normal_impulse_ns):entries[-1]=row
		while entries.size()>MAX_AGE+1:entries.pop_front()
		witnesses[id]=entries
	previous_velocity=state.linear_velocity;previous_angular=state.angular_velocity
func accepted_witness(id:int,accepted_frame:int)->Dictionary:
	var frame:=Engine.get_physics_frames()
	var chosen:Dictionary={}
	for row in witnesses.get(id,[]):
		var distance:=absi(int(row.frame)-accepted_frame)
		var incoming:Vector3=row.incoming
		if distance>2 or frame-int(row.frame)>MAX_AGE or incoming.length()<=.05:continue
		if chosen.is_empty() or distance<absi(int(chosen.frame)-accepted_frame) or (distance==absi(int(chosen.frame)-accepted_frame) and float(row.normal_impulse_ns)>float(chosen.normal_impulse_ns)):
			chosen=row
	return chosen.duplicate(true)
