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
# Bounded read-only real manifold cache; deferred destructible callbacks
# can query only recent measured tread contact, never a guessed approach.
var fitting_contact_tick:=0
var fitting_contact_manifolds:Dictionary={}
# Actual solver witness for the scored wildlife proxy replacement. The
# strongest contact is retained briefly across body_entered/deferred ordering.
var wildlife_witnesses:Dictionary={}
func wildlife_contact_witness(target:Node)->Dictionary:
	if not is_instance_valid(target):return {}
	var witness:Dictionary=wildlife_witnesses.get(target.get_instance_id(),{})
	if witness.is_empty() or Engine.get_physics_frames()-int(witness.frame)>3:return {}
	return witness.duplicate()

# Independent review: a direct static prop proxy rebounds before its
# deferred release callback. Keep the actual earlier manifold, never infer
# its approach direction from already-rebounded current tire velocity.
const STATIC_FRACTURE_FLAG:="--career-static-fracture-manifold-review"
var static_fracture_review:=WorldPreviewProfile.enabled(STATIC_FRACTURE_FLAG)
var static_fracture_witnesses:Dictionary={}
func static_fracture_witness(target:Node)->Dictionary:
	if not static_fracture_review or not is_instance_valid(target):return {}
	var witness:Dictionary=static_fracture_witnesses.get(target.get_instance_id(),{})
	if witness.is_empty() or Engine.get_physics_frames()-int(witness.frame)>3:return {}
	return witness.duplicate()

func static_fracture_input(target:Node,legacy_incoming:Vector3,legacy_normal:Vector3)->Dictionary:
	var witness:=static_fracture_witness(target)
	if witness.is_empty():return {"incoming":legacy_incoming,"normal":legacy_normal,"witness":{}}
	return {"incoming":witness.incoming,"normal":witness.normal,"witness":witness}

func _integrate_forces(state:PhysicsDirectBodyState3D) -> void:
	var contacts:Array[Dictionary]=[]
	surface_manifolds.clear()
	fitting_contact_tick+=1
	for key in fitting_contact_manifolds.keys():
		if fitting_contact_tick-int(fitting_contact_manifolds[key].tick)>2:fitting_contact_manifolds.erase(key)
	var frame:=Engine.get_physics_frames()
	for id in wildlife_witnesses.keys():
		if frame-int(wildlife_witnesses[id].frame)>3:wildlife_witnesses.erase(id)
	if static_fracture_review:
		for id in static_fracture_witnesses.keys():
			if frame-int(static_fracture_witnesses[id].frame)>3:static_fracture_witnesses.erase(id)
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
				if get_meta("mechanical_fitting_id","stock")=="ice_studs":
					var local:Vector3=state.transform.basis.inverse()*offset
					var normal_local:Vector3=state.transform.basis.inverse()*normal
					# A cylindrical collision proxy often reports its rim edge at
					# +/- half width even on a tread-on-wall hit. Require a radial
					# normal, not the sidewall axis, and actual outer tread radius.
					var tread:=Vector2(local.x,local.y).length()>=deformation.radius*.75 and absf(local.z)<=deformation.width*.55 and absf(normal_local.z)<.35
					var approach:=maxf(0.,(snow_previous_velocity+snow_previous_angular.cross(offset)).dot(normal))
					if tread and approach>0.0:
						var k:=collider.get_instance_id();var work:=.5*j*approach
						var old:Dictionary=fitting_contact_manifolds.get(k,{})
						if old.is_empty() or work>=float(old.normal_work_j):fitting_contact_manifolds[k]={"tick":fitting_contact_tick,"impulse_ns":j,"normal_approach_mps":approach,"normal_work_j":work,"point":point,"tread_contact":true}
				if static_fracture_review and collider is DescentTarget and collider.kind<3 and not collider.broken:
					var approach:=snow_previous_velocity.dot(normal)
					if snow_previous_velocity.is_finite() and approach>.05:
						var id:int=collider.get_instance_id()
						var earlier:Dictionary=static_fracture_witnesses.get(id,{})
						# Strongest qualifying contact in this short collision
						# window; separating/rebound samples cannot erase it.
						if earlier.is_empty() or j>float(earlier.solver_impulse_ns):
							static_fracture_witnesses[id]={"frame":frame,"point":point,"normal":normal,"incoming":snow_previous_velocity,"solver_after":state.linear_velocity,"solver_impulse_ns":j}
				if collider.is_in_group("wildlife_proxy"):
					var id:int=collider.get_instance_id()
					var old:Dictionary=wildlife_witnesses.get(id,{})
					if old.is_empty() or int(old.frame)!=frame or j>float(old.solver_impulse_ns):
						wildlife_witnesses[id]={"frame":frame,"contact":point,"normal":normal,"incoming":snow_previous_velocity,"solver_after":state.linear_velocity,"solver_impulse":impulse,"solver_impulse_ns":j,"normal_slip":snow_previous_velocity.dot(normal)}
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

func fitting_tread_evidence(body:Node)->Dictionary:
	if not is_instance_valid(body):return {}
	var measured:Dictionary=fitting_contact_manifolds.get(body.get_instance_id(),{})
	if measured.is_empty() or fitting_contact_tick-int(measured.tick)>2:return {}
	return measured.duplicate(true)
