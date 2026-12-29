extends RefCounted
## Opt-in one-time support depenetration for a newly fractured panel. Never
## move an existing flying body, change velocity, resize shapes or change
## solver contact/parent impulse. Regional collision geometry remains actual.
const CAP_M:=.16
const NORMAL_CLEARANCE_M:=.006
const RAY_AGREEMENT_M:=.035
static func solve(world:Node3D,pose:Transform3D,solver_size:Vector3)->Dictionary:
	var result:Dictionary={"status":"unsupported","lift_m":0.,"initial_min_clearance_m":0.,"support_rays":0}
	if not is_instance_valid(world) or not is_instance_valid(world.regional_stream) or not is_instance_valid(world.regional_stream.collider) or not pose.origin.is_finite() or not solver_size.is_finite():return result
	var stream:RegionalTerrainStream=world.regional_stream
	var space:=world.get_world_3d().direct_space_state
	var min_clearance:=INF
	# Query the actual eight oriented collision-box corners. Source exact
	# triangle interpolation provides expected height; actual ray must hit
	# the same resident terrain collider, not a prop, tree or visual proxy.
	for x:float in [-1.,1.]:
		for y:float in [-1.,1.]:
			for z:float in [-1.,1.]:
				var point:=pose*(solver_size*.5*Vector3(x,y,z))
				if world.outside_map(point) or not stream.fine.has(stream._key(point)):
					result.status="outside_or_unresident";return result
				var expected:float=world.surface_fx_height(point.x,point.z)
				if not is_finite(expected):result.status="invalid_surface";return result
				var center:=Vector3(point.x,expected,point.z)
				var rq:=PhysicsRayQueryParameters3D.create(center+Vector3.UP*.25,center-Vector3.UP*.25,1)
				rq.hit_back_faces=true
				var hit:=space.intersect_ray(rq)
				if hit.is_empty() or hit.collider!=stream.collider or absf(hit.position.y-expected)>RAY_AGREEMENT_M:
					result.status="actual_support_mismatch";return result
				result.support_rays+=1
				min_clearance=minf(min_clearance,point.y-float(hit.position.y))
	result.initial_min_clearance_m=min_clearance
	var lift:=maxf(0.,NORMAL_CLEARANCE_M-min_clearance)
	if min_clearance>=0.0:result.status="free";return result
	if lift>CAP_M:result.status="penetration_exceeds_cap";return result
	result.status="corrected";result.lift_m=lift;result.expected_after_clearance_m=min_clearance+lift
	return result
