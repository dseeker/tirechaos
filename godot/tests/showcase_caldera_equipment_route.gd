extends RefCounted
## Existing named source physical catalogue target, no target movement.
## Shape sweep excludes ordinary ground support; separate sampled actual
## collider height/terrain grade and source obstruction envelope.
static func choose(g:Node3D,target:DescentTarget)->Dictionary:
	var spec:Dictionary=g.effective_spec();var r:float=spec.radius
	var collider:CollisionShape3D
	for child in g.tire.get_children():
		if child is CollisionShape3D:collider=child;break
	if collider==null:return {}
	var site:=target.global_position
	var space:PhysicsDirectSpaceState3D=g.world.get_world_3d().direct_space_state
	var stats:Dictionary={"terrain":0,"start_clear":0,"sweep":0,"named":0}
	var candidates:Array[Dictionary]=[]
	var source_sun:Vector3=g.world.sky_sun_direction.normalized()
	var start_rim:Vector2=CalderaRadialRegion.START_RIM
	var preferred:=Vector2(site.x,site.z)-start_rim
	var bearing:=rad_to_deg(preferred.angle())
	for heading:float in [bearing,bearing+15.,bearing-15.,bearing+30.,bearing-30.,bearing+45.,bearing-45.,0.,90.,180.,270.]:
		var h:=deg_to_rad(heading);var dir:=Vector3(cos(h),0.,sin(h))
		for distance:float in [r+8.0,r+10.0,r+6.0,r+5.0,r+12.0]:
			var start:=site-dir*distance
			if g.world.outside_map(start) or g.world.surface_kind(start.x,start.z)=="LAVA" or g.world.normal_at(start.x,start.z).y<.75:continue
			start.y=CareerLaunchProfile.seated_y(g.world,start.x,start.z,spec,h)+.06
			var tangent:=dir.slide(g.world.normal_at(start.x,start.z)).normalized()
			if not tangent.is_finite():continue
			var safe:=true
			for i in 12:
				var p:=start+tangent*(distance*float(i)/12.)
				if g.world.outside_map(p) or g.world.surface_kind(p.x,p.z)=="LAVA" or g.world.normal_at(p.x,p.z).y<.72:safe=false;break
				var seat:=CareerLaunchProfile.required_center_height(g.world,p.x,p.z,r,float(spec.width),h)
				if seat-p.y>.20 or p.y-seat>1.0:safe=false;break
				if not g.world.regional_stream.fine.has(g.world.regional_stream._key(p)):safe=false;break
				var ground_y:float=g.world.surface_fx_height(p.x,p.z)
				var rp:=Vector3(p.x,ground_y,p.z);var ray:=PhysicsRayQueryParameters3D.create(rp+Vector3.UP*.3,rp-Vector3.UP*.3,1)
				var actual:=space.intersect_ray(ray)
				if actual.is_empty() or actual.collider!=g.world.regional_stream.collider or absf(actual.position.y-ground_y)>.035:safe=false;break
			if not safe:continue
			stats.terrain+=1
			var pose:=Transform3D(Basis(Vector3.UP,-h),start)*collider.transform
			var q:=PhysicsShapeQueryParameters3D.new();q.shape=collider.shape;q.transform=pose;q.collision_mask=2|8;q.exclude=[g.tire.get_rid()]
			if not space.intersect_shape(q,8).is_empty():continue
			stats.start_clear+=1
			q.motion=tangent*(distance+.25)
			var cast:=space.cast_motion(q)
			if cast.size()!=2 or cast[1]>=1. or cast[0]<=.02:continue
			stats.sweep+=1
			var clear_fraction:=cast[0];var unsafe:=cast[1]
			q.transform.origin+=q.motion*minf(1.,unsafe+.02);q.motion=Vector3.ZERO
			var hits:=space.intersect_shape(q,8)
			if hits.is_empty():continue
			var exact:=true
			for hit in hits:
				if hit.collider!=target:exact=false;break
			if not exact:continue
			# Actual center obstruction ray excludes the ground contact strip
			# and must hit the same named target, not a blocking regional prop.
			var ahead:=site+Vector3.UP*.25
			var sight:=PhysicsRayQueryParameters3D.create(start,ahead,1|2|8,[g.tire.get_rid()])
			var seen:=space.intersect_ray(sight)
			if seen.is_empty() or seen.collider!=target:continue
			stats.named+=1
			var side:=dir.cross(Vector3.UP).normalized()
			candidates.append({"heading":heading,"start":start,"tangent":tangent,"safe":clear_fraction,"unsafe":unsafe,"distance":distance,"planned_source_sun_side_dot":absf(side.dot(source_sun))})
	if candidates.is_empty():return {}
	candidates.sort_custom(func(a:Dictionary,b:Dictionary)->bool:
		var da:=Vector2(a.start.x,a.start.z).distance_to(start_rim);var db:=Vector2(b.start.x,b.start.z).distance_to(start_rim)
		return da<db if not is_equal_approx(da,db) else a.planned_source_sun_side_dot>b.planned_source_sun_side_dot)
	var chosen:=candidates[0];chosen["stats"]=stats;chosen["source_sun_direction"]=LabTrace.vec(source_sun);return chosen
