extends RefCounted
# Shared actual swept shape and authored target selection for both diagnostic and native capture.
static func choose(g:Node3D)->Dictionary:
	var spec:Dictionary=g.effective_spec();var r:float=spec.radius
	var collider:CollisionShape3D
	for child in g.tire.get_children():
		if child is CollisionShape3D:collider=child;break
	if collider==null:return {}
	var targets:Array[DescentTarget]=[]
	for node in g.world.targets.get_children():
		if node is DescentTarget and node.kind==0 and not node.broken and is_instance_valid(node.moving_body):targets.append(node)
	targets.sort_custom(func(a:DescentTarget,b:DescentTarget):return a.target_id<b.target_id)
	var space:PhysicsDirectSpaceState3D=g.world.get_world_3d().direct_space_state
	var stats:Dictionary={"targets":targets.size(),"grade":0,"start_clear":0,"sweep":0,"named":0}
	# Actual short in-flight staging (3–9m approach). No target movement.
	for item in targets:
		var body:RigidBody3D=item.moving_body;var site:=body.global_position
		if g.world.normal_at(site.x,site.z).y<.83:continue
		for heading:float in [0.,15.,-15.,45.,-45.,90.,-90.,180.]:
			var h:=deg_to_rad(heading);var dir:=Vector3(cos(h),0,sin(h))
			for distance:float in [r+3.0,r+4.0,r+2.4,r+5.0,r+8.0]:
				var start:=site-dir*distance;start.y=CareerLaunchProfile.seated_y(g.world,start.x,start.z,spec,h)
				if g.world.normal_at(start.x,start.z).y<.83 or g.world.outside_map(start):continue
				var tangent:=dir.slide(g.world.normal_at(start.x,start.z)).normalized()
				var grade:=true
				# Actual terrain support envelope along the proposed swept path.
				# Check slopes, no hidden mesh wall or major upstream penetration.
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
				stats.start_clear+=1
				# The actual tire collider—not a central point ray—is swept to
				# find the first prop. At the unsafe fraction, witness named body.
				q.motion=tangent*(distance+.25)
				var cast:=space.cast_motion(q)
				if cast.size()!=2 or cast[1]>=1. or cast[0]<=.02:continue
				stats.sweep+=1
				var unsafe:=cast[1];var clear_fraction:=cast[0]
				q.transform.origin+=q.motion*minf(1.,unsafe+.02);q.motion=Vector3.ZERO
				var colliders:=space.intersect_shape(q,8)
				if colliders.is_empty():continue
				var exact:=true
				for hit in colliders:
					if hit.collider!=body:exact=false;break
				if not exact:continue
				stats.named+=1
				print("CRATE_STAGE_CANDIDATE ",JSON.stringify({"id":item.target_id,"heading":heading,"distance":distance,"start":LabTrace.vec(start),"target":LabTrace.vec(site),"tangent":LabTrace.vec(tangent),"cast_safe":clear_fraction,"cast_unsafe":unsafe,"named_first_contact":true,"stats":stats}))
				return {"target":item,"heading_deg":heading,"start":start,"direction":dir,"tangent":tangent,"safe":clear_fraction,"unsafe":unsafe}
	print("CRATE_STAGE_NO_CANDIDATES ",JSON.stringify(stats));return {}
