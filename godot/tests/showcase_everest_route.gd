extends RefCounted
## QA-only candidate selection against actual current DEM and active Jolt bodies.
## Never move, spawn, freeze, hit or score a target. A query is not a solver hit.
const END_T:=.64
const GRAVITY:=9.82
const STEP:=.025
const MIN_SPEED:=100./3.6
static func source_relief(world:Node3D,p:Vector3)->Dictionary:
	var h:float=world.height(p.x,p.z);var relief:=0.;var max_grade:=0.;var best:=Vector3.ZERO
	for angle in range(0,360,30):
		var a:=deg_to_rad(float(angle));var dir:=Vector3(cos(a),0,sin(a));var q:=p+dir*60.
		if world.outside_map(q):continue
		var delta:=absf(float(world.height(q.x,q.z))-h)
		if delta>relief:relief=delta;best=q
		for i in [1,2,3]:
			var v:=p+dir*float(i)*20.;var n:Vector3=world.normal_at(v.x,v.z)
			max_grade=maxf(max_grade,rad_to_deg(acos(clampf(n.y,-1.,1.))))
	return {"center":LabTrace.vec(Vector3(p.x,h,p.z)),"relief_60m":relief,"max_grade_deg":max_grade,"max_relief_site":LabTrace.vec(Vector3(best.x,world.height(best.x,best.z),best.z))}
static func _position(start:Vector3,v:Vector3,t:float)->Vector3:return start+v*t+Vector3.DOWN*(.5*GRAVITY*t*t)
static func _first_contact(space:PhysicsDirectSpaceState3D,g:Node3D,target:RigidBody3D,shape:Shape3D,local:Transform3D,basis:Basis,spin:Vector3,start:Vector3,v:Vector3,conservative:bool)->Dictionary:
	var total:=ceili(END_T/STEP)
	var last:=0.
	for i in total:
		var t:=minf(float(i+1)*STEP,END_T)
		var previous_pose:=_position(start,v,last);var next_pose:=_position(start,v,t)
		var body_basis:=basis if conservative else Basis(spin.normalized(),spin.length()*last)*basis
		var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape;q.transform=Transform3D(body_basis,previous_pose)*local;q.collision_mask=1|2;q.exclude=[g.tire.get_rid()]
		var initial:=space.intersect_shape(q,8)
		if not initial.is_empty():
			if last<=0.:return {"ok":false,"reason":"initial_overlap"}
			for hit in initial:
				if hit.collider!=target:return {"ok":false,"reason":"other_before_named"}
			return {"ok":true,"time":last,"safe":0.,"unsafe":0.,"mode":"segment_overlap","conservative":conservative}
		q.motion=next_pose-previous_pose
		var cast:=space.cast_motion(q)
		if cast.size()!=2:return {"ok":false,"reason":"invalid_sweep"}
		if cast[1]<1.:
			q.transform.origin+=q.motion*minf(1.,cast[1]+.06);q.motion=Vector3.ZERO
			var hits:=space.intersect_shape(q,8)
			if hits.is_empty():return {"ok":false,"reason":"ambiguous_sweep"}
			for hit in hits:
				if hit.collider!=target:return {"ok":false,"reason":"other_before_named"}
			return {"ok":true,"time":lerpf(last,t,cast[1]),"safe":cast[0],"unsafe":cast[1],"mode":"swept","conservative":conservative}
		last=t
	return {"ok":false,"reason":"no_named_hit"}
static func choose(g:Node3D,target:RigidBody3D)->Dictionary:
	if not is_instance_valid(target) or target.freeze or target.mass<=0. or target.collision_layer!=2:return {}
	var radius:float=g.radius;var width:float=g.spec.width
	var sphere:=SphereShape3D.new();sphere.radius=sqrt(radius*radius+width*width*.25)*1.01
	var collider:CollisionShape3D
	for child in g.tire.get_children():
		if child is CollisionShape3D:collider=child;break
	if collider==null or collider.shape==null:return {}
	var site:=target.global_position;var target_v:=target.linear_velocity
	var relief:=source_relief(g.world,site)
	if relief.relief_60m<20. and relief.max_grade_deg<50.:return {}
	var normal:Vector3=g.world.normal_at(site.x,site.z);var downhill:=Vector3(normal.x,0,normal.z).normalized()
	if downhill.length_squared()<.2:return {}
	var space:PhysicsDirectSpaceState3D=g.world.get_world_3d().direct_space_state
	var counts:Dictionary={"path":0,"clearance":0,"sphere":0,"cylinder":0,"rejected":{}}
	for azimuth:float in [0.,30.,-30.,60.,-60.,90.,-90.,120.,-120.,180.]:
		var direction:=downhill.rotated(Vector3.UP,deg_to_rad(azimuth));var yaw:=atan2(-direction.z,direction.x)
		for horizontal:float in [22.,26.,18.]:
			for vertical:float in [-22.,-18.,-26.]:
				var v:=direction*horizontal+Vector3.UP*vertical
				if v.length()<MIN_SPEED:continue
				# Predict actual target current velocity to terminal aim. The final
				# independent solver replay can still reject moving/rotating bodies.
				var end:=site+target_v*END_T
				var start:=end-v*END_T-Vector3.DOWN*(.5*GRAVITY*END_T*END_T)
				if g.world.outside_map(start) or start.y-g.world.height(start.x,start.z)-sphere.radius<4.:continue
				counts.path+=1
				var clear:=true
				for i in 12:
					var at:=_position(start,v,float(i)*STEP)
					if g.world.outside_map(at) or at.y-g.world.height(at.x,at.z)-sphere.radius<1.0:clear=false;break
				if not clear:continue
				counts.clearance+=1
				var basis:=Basis(direction,deg_to_rad(13.))*Basis(Vector3.UP,yaw)
				var spin:=basis.z*(-CareerLaunchProfile.launch_spin(horizontal,radius))+direction*3.0+Vector3.UP*1.2
				var bound:=_first_contact(space,g,target,sphere,Transform3D.IDENTITY,basis,spin,start,v,true)
				if not bound.ok:
					counts.rejected[bound.reason]=int(counts.rejected.get(bound.reason,0))+1;continue
				counts.sphere+=1
				var actual:=_first_contact(space,g,target,collider.shape,collider.transform,basis,spin,start,v,false)
				if not actual.ok:
					counts.rejected[actual.reason]=int(counts.rejected.get(actual.reason,0))+1;continue
				var contact:Vector3=_position(start,v,float(actual.time))
				if actual.time<.38 or start.y-contact.y<8. or Vector2(start.x-contact.x,start.z-contact.z).length()<6.:continue
				counts.cylinder+=1
				return {"target":target,"id":str(target.get_meta("target_id")),"target_category":str(target.get_meta("target_category")),"target_mass":target.mass,"target_start":site,"target_velocity":target_v,"start":start,"velocity":v,"basis":basis,"spin":spin,"heading":fposmod(rad_to_deg(atan2(direction.x,-direction.z)),360.),"actual_initial_clearance":start.y-g.world.height(start.x,start.z)-radius,"source_relief":relief,"sphere":bound,"cylinder":actual,"counts":counts}
	print("EVEREST_BALLISTIC_REJECT_ROUTE ",JSON.stringify({"id":str(target.get_meta("target_id")),"relief":relief,"counts":counts}))
	return {}
