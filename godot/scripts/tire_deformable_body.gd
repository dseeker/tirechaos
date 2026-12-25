class_name TireDeformableBody
extends RigidBody3D
## Read-only physics contact telemetry. Actual collision response remains
## Godot/Jolt's default rigid solver. No custom force integration.
var deformation:=TireContactDeformer.new()
# Optional next-gen DEM snow contact sink. No change to default tire response.
var snow_contact_sink:Callable
var everest_target_contact_sink:Callable
var snow_previous_velocity:=Vector3.ZERO
var snow_previous_angular:=Vector3.ZERO
# Read-only actual solver manifold for visual-only terrain effects.
var surface_manifolds:Array[Dictionary]=[]

func _integrate_forces(state:PhysicsDirectBodyState3D) -> void:
	var contacts:Array[Dictionary]=[]
	surface_manifolds.clear()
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
			var collider:=state.get_contact_collider_object(i)
			if is_instance_valid(collider):
				var slip:float=maxf((state.linear_velocity+state.angular_velocity.cross(offset)).slide(normal).length(),(snow_previous_velocity+snow_previous_angular.cross(offset)).slide(normal).length())
				if collider is StaticBody3D:
					surface_manifolds.append({"collider":collider,"point":point,"incoming":snow_previous_velocity,"velocity":state.linear_velocity,"impulse":j,"slip":slip,"dt":state.step})
				if snow_contact_sink.is_valid() and collider.is_in_group("everest_snow_surface"):
					snow_contact_sink.call(point,snow_previous_velocity,j,mass,deformation.radius,state.step,state.linear_velocity,deformation.width,slip)
				if everest_target_contact_sink.is_valid() and collider.is_in_group("everest_nextgen_target"):
					everest_target_contact_sink.call(collider,point,snow_previous_velocity,j)
			contacts.append({"point":point,"normal":normal,"impulse":j})
	deformation.advance(state.transform,contacts,mass,state.total_gravity.length(),state.step)

	snow_previous_velocity=state.linear_velocity
	snow_previous_angular=state.angular_velocity
