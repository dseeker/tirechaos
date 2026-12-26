class_name WildlifeRagdoll
extends Node3D
## Articulated finite-mass Jolt impact. The original source rig supplies the
## skinned mesh. The initial paired impulse drives real bone bodies; after
## actual terrain contact and settling their exact poses can become one
## passive finite-mass collision compound (not a standing recovery).
const BONE_CHILDREN := {
	"hips":"spine", "spine":"spine1", "spine1":"chest", "chest":"neck",
	"neck":"neck1", "neck1":"head", "head":"",
	"shoulder_l":"upperarm_l", "upperarm_l":"forearm_l", "forearm_l":"front_cannon_l", "front_cannon_l":"front_hoof_l",
	"shoulder_r":"upperarm_r", "upperarm_r":"forearm_r", "forearm_r":"front_cannon_r", "front_cannon_r":"front_hoof_r",
	"thigh_l":"shin_l", "shin_l":"hind_cannon_l", "hind_cannon_l":"hind_hoof_l",
	"thigh_r":"shin_r", "shin_r":"hind_cannon_r", "hind_cannon_r":"hind_hoof_r"
}
var skeleton: Skeleton3D
var bodies: Dictionary={}
var body_to_bone: Dictionary={}
var joints: Array[ConeTwistJoint3D]=[]
var anchor_pairs: Array[Dictionary]=[]
var saved_motion: Dictionary={}
var total_mass:=0.0
var initial_impulse:=Vector3.ZERO
var elapsed:=0.0
var active:=false
var frozen:=false
var scale_reference:=1.0
var rested_for:=0.0
var grounded:=false
var damping_applied:=false
var course_contact_enabled:=false
var initial_torque:=Vector3.ZERO
var local_impulse_energy:=0.0

func initialize(rig: Skeleton3D, size: Vector3, mass: float, impact_velocity: Vector3, impulse: float, impact_point: Vector3=Vector3.INF, base_velocity: Vector3=Vector3.ZERO, coupled_impulse: Vector3=Vector3.INF,internal_energy_budget:float=INF) -> bool:
	skeleton=rig
	scale_reference=size.y
	skeleton.force_update_all_bone_transforms()
	var ids: Dictionary={}
	for index in skeleton.get_bone_count():
		ids[String(skeleton.get_bone_name(index)).to_lower()]=index
	for key in BONE_CHILDREN:
		if not ids.has(key): continue
		var index: int=ids[key]
		var bone:=skeleton.global_transform*skeleton.get_bone_global_pose(index)
		var endpoint:=bone.origin + bone.basis.y*size.y*0.12
		if ids.has(BONE_CHILDREN[key]):
			endpoint=(skeleton.global_transform*skeleton.get_bone_global_pose(ids[BONE_CHILDREN[key]])).origin
		elif key=="head":
			endpoint=bone.origin+skeleton.global_basis.z*size.z*0.14
		var segment:=endpoint-bone.origin
		var length:=segment.length()
		if length<0.015: continue
		var body:=RigidBody3D.new()
		body.name="Bone_"+key
		body.add_to_group("wildlife_passive_bone")
		body.freeze=true
		body.collision_layer=0
		body.collision_mask=1
		body.mass=mass*0.10 if key in ["hips","spine","spine1","chest"] else mass*0.018
		# First airborne phase retains the real transferred momentum; terrain
		# friction and later damping settle the articulation.
		body.linear_damp=.18
		body.angular_damp=.40
		body.can_sleep=false
		body.contact_monitor=true
		body.max_contacts_reported=2
		var pm:=PhysicsMaterial.new();pm.friction=.88;pm.bounce=.06;body.physics_material_override=pm
		var capsule:=CapsuleShape3D.new()
		var thick: bool=key in ["hips","spine","spine1","chest"]
		capsule.radius=maxf(0.018,minf(size.x*(0.32 if thick else (0.25 if key=="head" else 0.13)),length*0.65))
		capsule.height=maxf(capsule.radius*2,length+capsule.radius*0.7)
		var shape:=CollisionShape3D.new()
		shape.shape=capsule
		body.add_child(shape)
		add_child(body)
		# Align the capsule's longitudinal local Y axis to the bone segment.
		var y:=segment.normalized()
		var helper:=Vector3.UP if absf(y.dot(Vector3.UP))<0.9 else Vector3.RIGHT
		var x:=helper.cross(y).normalized()
		var z:=x.cross(y).normalized()
		body.global_transform=Transform3D(Basis(x,y,z),bone.origin+segment*0.5)
		body_to_bone[index]=body.global_transform.affine_inverse()*bone
		bodies[index]=body
		total_mass+=body.mass
	if bodies.size()<8:
		return false
	# Normalize the masses so the transfer derives from the specified animal mass.
	for index in bodies:
		var body: RigidBody3D=bodies[index]
		body.mass*=mass/total_mass
	total_mass=mass
	# Cone joints have actual solver constraints: short limbs and torso chains
	# cannot separate, and twist/swing limits prevent 360-degree contortions.
	for index in bodies:
		var parent:=skeleton.get_bone_parent(index)
		while parent>=0 and not bodies.has(parent):
			parent=skeleton.get_bone_parent(parent)
		if parent<0: continue
		var body: RigidBody3D=bodies[index]
		var parent_body: RigidBody3D=bodies[parent]
		var joint:=ConeTwistJoint3D.new()
		joint.name="Joint_"+str(index)
		add_child(joint)
		var frame:=skeleton.global_transform*skeleton.get_bone_global_pose(index)
		var key:=String(skeleton.get_bone_name(index)).to_lower()
		var torso:=key in ["spine","spine1","chest"]
		# Cone axis is local X; anchor at the anatomical bone origin and orient
		# it along the child's capsule axis.
		var axis:=body.global_basis.y
		var up:=Vector3.UP if absf(axis.dot(Vector3.UP))<0.9 else Vector3.RIGHT
		var side:=axis.cross(up).normalized()
		var normal:=side.cross(axis).normalized()
		joint.global_transform=Transform3D(Basis(axis,normal,side),frame.origin)
		joint.swing_span=deg_to_rad(20.0 if torso else 48.0)
		joint.twist_span=deg_to_rad(12.0 if torso else 24.0)
		joint.bias=0.3
		joint.relaxation=1.0
		joint.exclude_nodes_from_collision=true
		joint.node_a=joint.get_path_to(parent_body)
		joint.node_b=joint.get_path_to(body)
		joints.append(joint)
		anchor_pairs.append({"a":parent_body,"b":body,"local_a":parent_body.to_local(frame.origin),"local_b":body.to_local(frame.origin)})
	# Direct tire impacts supply the paired vector from the two-body solver.
	# Independent rig probes may use an explicitly bounded local test impulse.
	initial_impulse=coupled_impulse if coupled_impulse.is_finite() else impact_velocity.normalized()*clampf(impulse,0,mass*12.0)
	if not impact_point.is_finite(): impact_point=skeleton.global_position
	var nearest: RigidBody3D
	var distance:=INF
	for body in bodies.values():
		var length: float=body.global_position.distance_squared_to(impact_point)
		if length<distance:
			distance=length
			nearest=body
	# Split the exact transferred linear momentum into distributed translation
	# and a localized impact. Noncentral force contributes a real angular impulse.
	var local_push:=initial_impulse*0.28
	local_push=local_push.limit_length(nearest.mass*4.5)
	# A localized impulse causes relative bone motion. Bound its added
	# internal energy by the dissipated energy from the same two-body hit.
	var inverse_relative:=maxf(0.0,1.0/nearest.mass-1.0/mass)
	if is_finite(internal_energy_budget) and inverse_relative>0.0:
		local_push=local_push.limit_length(sqrt(maxf(0.0,internal_energy_budget*.60)*2.0/inverse_relative))
	local_impulse_energy=.5*local_push.length_squared()*inverse_relative
	var shared: Vector3=(initial_impulse-local_push)/mass
	for index in bodies:
		var body: RigidBody3D=bodies[index]
		body.freeze=false
		body.linear_velocity=base_velocity+shared
		body.angular_velocity=Vector3.ZERO
	nearest.linear_velocity+=local_push/nearest.mass
	var arm:Vector3=(impact_point-nearest.global_position).limit_length(maxf(size.x,size.y)*.65)
	initial_torque=arm.cross(local_push)
	if is_finite(internal_energy_budget):
		var cap_shape:=nearest.get_child(0).shape as CapsuleShape3D
		# Conservative lower capsule principal inertia; the joint solver can
		# only dissipate/redistribute this bounded rotational contribution.
		var i_min:float=.4*nearest.mass*cap_shape.radius*cap_shape.radius
		initial_torque=initial_torque.limit_length(sqrt(2.0*i_min*maxf(0.0,internal_energy_budget-local_impulse_energy)))
	nearest.apply_torque_impulse(initial_torque)
	active=true
	return true

func sync_skeleton() -> void:
	if not active or not is_instance_valid(skeleton): return
	# Skeleton indices are in hierarchy order. Applying a local pose relative
	# to the current parent preserves the rigid segment offsets and skinning.
	for index in skeleton.get_bone_count():
		if not bodies.has(index): continue
		var body: RigidBody3D=bodies[index]
		var world_pose: Transform3D=body.global_transform*body_to_bone[index]
		var rig_pose:=skeleton.global_transform.affine_inverse()*world_pose
		var parent:=skeleton.get_bone_parent(index)
		var local:=rig_pose
		if parent>=0: local=skeleton.get_bone_global_pose(parent).affine_inverse()*rig_pose
		skeleton.set_bone_pose_position(index,local.origin)
		skeleton.set_bone_pose_rotation(index,local.basis.get_rotation_quaternion())
		skeleton.force_update_all_bone_transforms()

func constraint_error() -> float:
	var error:=0.0
	for pair in anchor_pairs:
		var a: Vector3=pair.a.to_global(pair.local_a)
		var b: Vector3=pair.b.to_global(pair.local_b)
		error=maxf(error,a.distance_to(b))
	return error

func aggregate_momentum() -> Vector3:
	var p:=Vector3.ZERO
	for body in bodies.values(): p+=body.mass*body.linear_velocity
	return p

func center_world() -> Vector3:
	var root: RigidBody3D=bodies.values()[0]
	return root.global_position

func step(delta: float) -> bool:
	if not active or frozen:return false
	elapsed+=delta
	var max_speed:=0.0;var max_spin:=0.0;grounded=false
	for body in bodies.values():
		if not body.global_position.is_finite() or not body.linear_velocity.is_finite():return false
		if body.linear_velocity.length()>40.0:body.linear_velocity=body.linear_velocity.limit_length(40.0)
		if body.angular_velocity.length()>14.0:body.angular_velocity=body.angular_velocity.limit_length(14.0)
		max_speed=maxf(max_speed,body.linear_velocity.length());max_spin=maxf(max_spin,body.angular_velocity.length())
		if body.get_contact_count()>0:
			for receiver in body.get_colliding_bodies():
				if receiver is StaticBody3D and (receiver.collision_layer&1)!=0:grounded=true;break
	# Initial paired response already accounted for the scored proxy. After
	# a brief separation window, the passive articulated bodies themselves
	# participate in real later tire/debris contacts, with no score callback.
	if elapsed>=.35 and not course_contact_enabled:
		course_contact_enabled=true
		for body in bodies.values():body.collision_layer=2;body.collision_mask=1|4|8
	# Let the hit visibly travel/tumble. Only actual contact, not time alone,
	# enables settling; a valid airborne ragdoll never stands up or snaps.
	if elapsed>.35 and grounded and not damping_applied:
		damping_applied=true
		for body in bodies.values():
			body.linear_damp=1.6;body.angular_damp=2.4
	if grounded and max_speed<.65 and max_spin<1.6:rested_for+=delta
	else:rested_for=0.0
	sync_skeleton()
	return elapsed>=1.55 and grounded and (rested_for>=.25 or elapsed>=5.0)

func compound(parent:Node3D)->RigidBody3D:
	# Preserve actual solver pose at handoff. No new guessed standing box,
	# teleport, or active controller. One compound replaces all joints.
	if not active or bodies.is_empty():return null
	var center:=Vector3.ZERO;var momentum:=Vector3.ZERO
	for b in bodies.values():
		if not b.global_position.is_finite() or not b.linear_velocity.is_finite():return null
		center+=b.global_position*b.mass;momentum+=b.linear_velocity*b.mass
	center/=total_mass
	var v:=momentum/total_mass
	var compound_body:=RigidBody3D.new();compound_body.name="InertAnimalBody"
	compound_body.top_level=true;compound_body.freeze=true;compound_body.mass=total_mass
	compound_body.collision_layer=0;compound_body.collision_mask=0;compound_body.can_sleep=true;compound_body.continuous_cd=true
	compound_body.linear_damp=1.8;compound_body.angular_damp=2.6
	var pm:=PhysicsMaterial.new();pm.friction=.94;pm.bounce=.04;compound_body.physics_material_override=pm
	compound_body.add_to_group("inert_wildlife")
	parent.add_child(compound_body);compound_body.global_transform=Transform3D(Basis.IDENTITY,center)
	var inertia_diag:=Vector3.ZERO;var angular_momentum:=Vector3.ZERO
	for b in bodies.values():
		var child:=b.get_child(0) as CollisionShape3D;var capsule:=child.shape as CapsuleShape3D
		var shape:=CollisionShape3D.new();shape.shape=capsule;compound_body.add_child(shape)
		shape.global_transform=child.global_transform
		# Approximate capsule mass inertia in the frozen compound frame.
		var r:Vector3=b.global_position-center;var ax:Vector3=b.global_basis.y.normalized()
		var i_long:float=.5*b.mass*capsule.radius*capsule.radius
		var i_cross:float=b.mass*(capsule.height*capsule.height+3.0*capsule.radius*capsule.radius)/12.0
		inertia_diag+=Vector3.ONE*i_cross+(i_long-i_cross)*ax*ax+b.mass*(Vector3.ONE*r.length_squared()-r*r)
		angular_momentum+=r.cross((b.linear_velocity-v)*b.mass)+i_cross*b.angular_velocity+(i_long-i_cross)*ax.dot(b.angular_velocity)*ax
	compound_body.inertia=Vector3(maxf(.0001,inertia_diag.x),maxf(.0001,inertia_diag.y),maxf(.0001,inertia_diag.z))
	var w:=angular_momentum/compound_body.inertia
	# Remove the terrain-only bone bodies before enabling the equivalent
	# persistent collider, never two active copies of the animal.
	release()
	compound_body.collision_layer=2;compound_body.collision_mask=1|4|8
	compound_body.freeze=false;compound_body.linear_velocity=v;compound_body.angular_velocity=w.limit_length(14.0)
	return compound_body

func freeze_motion(enable: bool) -> void:
	if not active or enable==frozen: return
	frozen=enable
	for index in bodies:
		var body: RigidBody3D=bodies[index]
		if enable:
			saved_motion[index]=[body.linear_velocity,body.angular_velocity,body.global_transform]
			body.freeze=true
		else:
			body.freeze=false
			if saved_motion.has(index):
				body.global_transform=saved_motion[index][2]
				body.linear_velocity=saved_motion[index][0]
				body.angular_velocity=saved_motion[index][1]
	if not enable: saved_motion.clear()

func release() -> void:
	active=false
	for joint in joints:
		joint.node_a=NodePath()
		joint.node_b=NodePath()
	for body in bodies.values():
		body.freeze=true
		body.collision_layer=0;body.collision_mask=0
	queue_free()
