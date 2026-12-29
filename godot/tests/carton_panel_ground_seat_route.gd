extends RefCounted
## Read-only candidate selection against actual loaded source-mapped body and terrain.
## A sweep is preflight, not a scored collision. Never unpark/move target.
static func choose(g:Node3D)->Dictionary:
	var spec:Dictionary=g.effective_spec();var r:float=spec.radius
	var collider:CollisionShape3D
	for child in g.tire.get_children():
		if child is CollisionShape3D:collider=child;break
	if collider==null or not is_instance_valid(g.world.regional_stream):return {}
	var targets:Array[DescentTarget]=[]
	for node in g.world.targets.get_children():
		if node is DescentTarget and node.kind==0 and not node.broken and is_instance_valid(node.light_body) and node.light_body.global_position.distance_to(g.tire.global_position)<65.:
			if g.world.regional_stream.fine.has(g.world.regional_stream._key(node.light_body.global_position)):targets.append(node)
	targets.sort_custom(func(a:DescentTarget,b:DescentTarget):return a.light_body.global_position.distance_squared_to(g.tire.global_position)<b.light_body.global_position.distance_squared_to(g.tire.global_position))
	var space:PhysicsDirectSpaceState3D=g.world.get_world_3d().direct_space_state
	var stats:Dictionary={"targets":targets.size(),"grade":0,"start_clear":0,"sweep":0,"named":0}
	var candidates:Array[Dictionary]=[];var light:Vector3=g.world.sky_sun_direction
	for item in targets:
		var body:CareerLightCarton=item.light_body;var site:=body.global_position
		if g.world.normal_at(site.x,site.z).y<.83:continue
		for heading:float in [0.,15.,-15.,45.,-45.,90.,-90.,180.,135.,-135.]:
			var h:=deg_to_rad(heading);var dir:=Vector3(cos(h),0,sin(h))
			for distance:float in [r+6.0,r+8.0,r+4.0,r+3.0]:
				var start:=site-dir*distance;start.y=CareerLaunchProfile.seated_y(g.world,start.x,start.z,spec,h)
				if start.distance_to(g.tire.global_position)>20. or g.world.normal_at(start.x,start.z).y<.83 or g.world.outside_map(start):continue
				var tangent:=dir.slide(g.world.normal_at(start.x,start.z)).normalized();var grade:=true
				for k in 6:
					var d:=distance*float(k)/6.;var p:=start+tangent*d
					if g.world.normal_at(p.x,p.z).y<.78:grade=false;break
					var seat:=CareerLaunchProfile.required_center_height(g.world,p.x,p.z,r,float(spec.width),h)
					if seat-p.y>.20 or p.y-seat>1.0:grade=false;break
				if not grade:continue
				stats.grade+=1
				var pose:=Transform3D(Basis(Vector3.UP,-h),start)*collider.transform
				var q:=PhysicsShapeQueryParameters3D.new();q.shape=collider.shape;q.transform=pose;q.collision_mask=2|8;q.exclude=[g.tire.get_rid()]
				if not space.intersect_shape(q,8).is_empty():continue
				stats.start_clear+=1;q.motion=tangent*(distance+.25)
				var cast:=space.cast_motion(q)
				if cast.size()!=2 or cast[1]>=1. or cast[0]<=.02:continue
				stats.sweep+=1
				q.transform.origin+=q.motion*minf(1.,cast[1]+.02);q.motion=Vector3.ZERO
				var colliders:=space.intersect_shape(q,8)
				if colliders.is_empty():continue
				var exact:=true
				for hit in colliders:
					if hit.collider!=body:exact=false;break
				if not exact:continue
				stats.named+=1
				var side_eye:=(-dir).rotated(Vector3.UP,deg_to_rad(50.))
				# Rank candidate by source-facing camera side and closely seated
				# launch. This is placement planning, not actual raster lighting.
				var score:=side_eye.dot(light)*2.-start.distance_to(g.tire.global_position)*.035+distance*.025
				candidates.append({"target":item,"heading_deg":heading,"start":start,"direction":dir,"tangent":tangent,"safe":cast[0],"unsafe":cast[1],"planned_sun_side_dot":side_eye.dot(light),"distance":distance,"rank":score})
	if candidates.is_empty():print("ACTUAL MAPPED CARTON PREFLIGHT NO CANDIDATE ",JSON.stringify(stats));return {}
	candidates.sort_custom(func(a:Dictionary,b:Dictionary):return float(a.rank)>float(b.rank))
	var best:Dictionary=candidates[0];best.stats=stats
	return best
