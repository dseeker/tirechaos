extends RefCounted
## Real resident terrain and first actual source cow collider preflight only.
## Never move/unpark the target, modify source geometry or score an impact.
static func choose(g:Node3D,target:DescentTarget)->Dictionary:
	var spec:Dictionary=g.effective_spec();var r:float=spec.radius
	var collider:CollisionShape3D
	for c in g.tire.get_children():
		if c is CollisionShape3D:collider=c;break
	if collider==null or not is_instance_valid(g.world.regional_stream):return {}
	var site:=target.to_global(target.animal_proxy_center());var space:PhysicsDirectSpaceState3D=g.world.get_world_3d().direct_space_state
	var stats:Dictionary={"terrain":0,"start_clear":0,"sweep":0,"named":0};var candidates:Array[Dictionary]=[]
	var sun:Vector3=g.world.sky_sun_direction.normalized();var initial:Vector3=g.tire.global_position
	for heading:float in [0.,15.,-15.,30.,-30.,45.,-45.,60.,-60.,90.,-90.,135.,-135.,180.]:
		var h:=deg_to_rad(heading);var dir:=Vector3(cos(h),0,sin(h))
		for distance:float in [r+9.,r+7.,r+11.,r+5.]:
			var start:=site-dir*distance
			if g.world.outside_map(start) or g.world.in_lake(start.x,start.z) or g.world.normal_at(start.x,start.z).y<.83:continue
			start.y=CareerLaunchProfile.seated_y(g.world,start.x,start.z,spec,h)+.04
			if start.distance_to(initial)>22.:continue
			var tangent:=dir.slide(g.world.normal_at(start.x,start.z)).normalized()
			var safe:=true
			for i in 12:
				var p:=start+tangent*(distance*float(i)/12.)
				if g.world.outside_map(p) or g.world.in_lake(p.x,p.z) or g.world.normal_at(p.x,p.z).y<.78 or not g.world.regional_stream.fine.has(g.world.regional_stream._key(p)):safe=false;break
				var seat:=CareerLaunchProfile.required_center_height(g.world,p.x,p.z,r,float(spec.width),h)
				if seat-p.y>.20 or p.y-seat>1.:safe=false;break
				var ground_y:float=g.world.surface_fx_height(p.x,p.z);var rp:=Vector3(p.x,ground_y,p.z)
				var ray:=PhysicsRayQueryParameters3D.create(rp+Vector3.UP*.3,rp-Vector3.UP*.3,1)
				var actual:=space.intersect_ray(ray)
				if actual.is_empty() or actual.collider!=g.world.regional_stream.collider or absf(actual.position.y-ground_y)>.035:safe=false;break
			if not safe:continue
			stats.terrain+=1
			var q:=PhysicsShapeQueryParameters3D.new();q.shape=collider.shape;q.transform=Transform3D(Basis(Vector3.UP,-h),start)*collider.transform;q.collision_mask=2|8;q.exclude=[g.tire.get_rid()]
			if not space.intersect_shape(q,8).is_empty():continue
			stats.start_clear+=1;q.motion=tangent*(distance+.25)
			var cast:=space.cast_motion(q)
			if cast.size()!=2 or cast[1]>=1. or cast[0]<=.02:continue
			stats.sweep+=1;q.transform.origin+=q.motion*minf(1.,cast[1]+.02);q.motion=Vector3.ZERO
			var hits:=space.intersect_shape(q,8)
			if hits.is_empty():continue
			var exact:=true
			for hit in hits:
				if hit.collider!=target:exact=false;break
			if not exact:continue
			var sight:=PhysicsRayQueryParameters3D.create(start,site,1|2|8,[g.tire.get_rid()]);var result:=space.intersect_ray(sight)
			if result.is_empty() or result.collider!=target:continue
			stats.named+=1
			var eye:=(-dir).rotated(Vector3.UP,deg_to_rad(50.))
			candidates.append({"heading_deg":heading,"start":start,"tangent":tangent,"distance":distance,"safe_fraction":cast[0],"unsafe_fraction":cast[1],"planned_source_sun_side_dot":eye.dot(sun),"rank":eye.dot(sun)*2.-start.distance_to(initial)*.035+distance*.025})
	if candidates.is_empty():print("ACTUAL WILDLIFE PREFLIGHT NO CANDIDATE ",JSON.stringify(stats));return {}
	candidates.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return float(a.rank)>float(b.rank))
	var best:Dictionary=candidates[0];best.stats=stats;best.source_sun_direction=LabTrace.vec(sun);return best
