extends RefCounted
## Only the already released fragment bodies retained across an actual result.
## Preserve actual finite body identities, pose, sleeping and solver velocities.
## Resume inside resident terrain on a subsequent live throw; no new forces,
## impulse, collision shapes, score, or teleport. Independent review.
const FLAG:="--career-persistent-debris-physics-review"
const STATE_KEY:="persistent_debris_review_motion"
const RESUME_RADIUS_M:=28.0
const PARK_RADIUS_M:=42.0

static func enabled()->bool:return WorldPreviewProfile.enabled(FLAG)
static func managed(body:RigidBody3D)->bool:return body.has_meta(STATE_KEY)
# Ordinary career Continue normally unfreezes all visible debris on READY.
# Retained managed bodies must stay parked until validated live residency.
static func ready_unfreeze_allowed(body:RigidBody3D)->bool:return not enabled() or not managed(body)

static func park(body:RigidBody3D)->void:
	var old:Dictionary=body.get_meta(STATE_KEY,{})
	if old.get("parked",false):
		if not body.freeze:body.freeze=true
		return
	body.set_meta(STATE_KEY,{"parked":true,"pose":body.global_transform,"velocity":body.linear_velocity,"spin":body.angular_velocity,"sleeping":body.sleeping})
	body.freeze=true

static func preserve_result(world:MountainWorld)->void:
	for child in world.debris.get_children():
		if child is RigidBody3D:park(child)

static func terrain_resident(world:MountainWorld,position:Vector3)->bool:
	if not position.is_finite() or world.outside_map(position):return false
	if is_instance_valid(world.regional_stream):
		# Fine tile is the actual physics surface. A scenic/visual resident
		# tile alone must never awaken a loose body over an unloaded seam.
		return world.regional_stream.fine.has(world.regional_stream._key(position))
	return is_instance_valid(world.surface)

static func resume(body:RigidBody3D)->bool:
	var saved:Dictionary=body.get_meta(STATE_KEY,{})
	if not saved.get("parked",false):return false
	# Replay restores the exact result frame; if that did not restore this
	# body, fail closed. No forced transform or position on resumption.
	if not body.global_transform.is_equal_approx(saved.pose):return false
	if not Vector3(saved.velocity).is_finite() or not Vector3(saved.spin).is_finite():return false
	body.freeze=false
	body.linear_velocity=saved.velocity
	body.angular_velocity=saved.spin
	body.sleeping=saved.sleeping
	saved.parked=false
	body.set_meta(STATE_KEY,saved)
	return true

static func sync(world:MountainWorld,tire_position:Vector3)->void:
	if not enabled():return
	for child in world.debris.get_children():
		if not child is RigidBody3D or not managed(child):continue
		var body:RigidBody3D=child
		var saved:Dictionary=body.get_meta(STATE_KEY)
		var distance:=body.global_position.distance_to(tire_position)
		var resident:=terrain_resident(world,body.global_position)
		if saved.parked:
			if not body.freeze:body.freeze=true
			if resident and body.visible and distance<=RESUME_RADIUS_M:resume(body)
		elif not resident or distance>PARK_RADIUS_M:
			# Called synchronously after terrain streaming and before the next
			# solver tick. Preserve exact last real physics state, no respawn.
			park(body)
