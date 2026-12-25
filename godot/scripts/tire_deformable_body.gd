class_name TireDeformableBody
extends RigidBody3D
## Read-only physics contact telemetry. Actual collision response remains
## Godot/Jolt's default rigid solver. No custom force integration.
var deformation:=TireContactDeformer.new()

func _integrate_forces(state:PhysicsDirectBodyState3D) -> void:
	var contacts:Array[Dictionary]=[]
	var center:=state.transform.origin
	for i in state.get_contact_count():
		var point:=state.get_contact_local_position(i) # world, per class reference
		var normal:=state.get_contact_local_normal(i)
		var impulse:=state.get_contact_impulse(i)
		if not point.is_finite() or not normal.is_finite() or not impulse.is_finite(): continue
		var offset:=point-center
		if normal.length_squared()<0.01 or offset.length_squared()<0.000001: continue
		normal=normal.normalized()
		# Jolt returns the contact normal globally. Orient outward toward the
		# manifold position; this avoids depending on backend normal sign.
		if normal.dot(offset)<0.0: normal=-normal
		var j:=absf(impulse.dot(normal))
		if j>0.00001:
			contacts.append({"point":point,"normal":normal,"impulse":j})
	deformation.advance(state.transform,contacts,mass,state.total_gravity.length(),state.step)
