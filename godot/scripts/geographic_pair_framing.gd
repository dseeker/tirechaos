extends RefCounted
## Camera-only actual pair envelope projection. No shape/mesh/body mutation.
## Target boxes/spheres/cylinders/capsules use conservative collider bounds;
## unsupported shapes fail closed, never replace real geometry by a small point.
const Fit=preload("res://scripts/impact_framing.gd")
const SAFE:=Rect2(.045,.055,.91,.89)
static func target_points(target:RigidBody3D)->PackedVector3Array:
	var pts:=PackedVector3Array()
	if not is_instance_valid(target):return pts
	for child in target.get_children():
		if not child is CollisionShape3D or child.disabled or child.shape==null:continue
		var e:=Vector3.ZERO
		if child.shape is BoxShape3D:e=child.shape.size*.5
		elif child.shape is SphereShape3D:e=Vector3.ONE*child.shape.radius
		elif child.shape is CylinderShape3D:e=Vector3(child.shape.radius,child.shape.height*.5,child.shape.radius)
		elif child.shape is CapsuleShape3D:e=Vector3(child.shape.radius,child.shape.height*.5,child.shape.radius)
		else:return PackedVector3Array()
		for x:float in [-1.,1.]:
			for y:float in [-1.,1.]:
				for z:float in [-1.,1.]:pts.append(child.global_transform*(e*Vector3(x,y,z)))
	return pts
static func project(cam:Camera3D,p:Vector3,basis:Basis,radius:float,width:float,points:PackedVector3Array)->Dictionary:
	var tire:=Fit.projected(cam,p,basis,radius,width)
	var viewport:=cam.get_viewport().get_visible_rect().size
	if not tire.valid or points.is_empty() or viewport.x<=0. or viewport.y<=0.:return {"valid":false,"full":false,"tire_full":false,"target_full":false,"ratio":0.0,"target_height":0.0}
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
	for point in points:
		if -cam.to_local(point).z<=cam.near*1.03:return {"valid":false,"full":false,"tire_full":tire.full,"target_full":false,"ratio":0.0,"target_height":0.0}
		var pixel:=cam.unproject_position(point)/viewport
		if not pixel.is_finite():return {"valid":false,"full":false,"tire_full":tire.full,"target_full":false,"ratio":0.0,"target_height":0.0}
		lo=lo.min(pixel);hi=hi.max(pixel)
	var target:=Rect2(lo,hi-lo);var tb:Rect2=tire.bounds;var union:=target.merge(tb)
	var half_x:=maxf(absf(union.position.x-.5),absf(union.end.x-.5))
	var half_y:=maxf(absf(union.position.y-.5),absf(union.end.y-.5))
	var ratio:=minf(SAFE.size.x*.5/maxf(.001,half_x),SAFE.size.y*.5/maxf(.001,half_y))
	return {"valid":true,"full":SAFE.encloses(union),"tire_full":tire.full,"target_full":SAFE.encloses(target),"ratio":ratio,"target_height":target.size.y,"tire_height":tb.size.y,"target_bounds":[target.position.x,target.position.y,target.end.x,target.end.y],"union_bounds":[union.position.x,union.position.y,union.end.x,union.end.y]}
static func aim(cam:Camera3D,focus:Vector3)->void:
	var direction:=focus-cam.global_position
	if direction.length()>.05:cam.look_at(focus,Vector3.UP if absf(direction.normalized().dot(Vector3.UP))<.995 else Vector3.FORWARD)
static func at_eye(cam:Camera3D,eye:Vector3,p:Vector3,basis:Basis,radius:float,width:float,points:PackedVector3Array,target:Vector3,focus:Vector3,mm:float)->Dictionary:
	var saved:=cam.global_transform
	cam.global_position=eye
	var choices:Array[Vector3]=[focus,p.lerp(target,.42),p.lerp(target,.52),p.lerp(target,.62),p.lerp(target,.72),p.lerp(target,.82)]
	var best:Dictionary={};var best_score:=-INF
	for center in choices:
		aim(cam,center)
		var view:=project(cam,p,basis,radius,width,points)
		if not view.valid:continue
		# The existing lens safety cap cannot widen below24mm; actual
		# already-wider 18mm Skate transition is retained, not faked.
		var requested:=mm*minf(1.,view.ratio*.985)
		var feasible:bool=view.full or requested>=24.02
		if not feasible:continue
		var aim_delta:=cam.global_basis.z.angle_to(saved.basis.z)
		var score:=minf(view.ratio,1.1)-aim_delta*.15
		if score>best_score:best_score=score;best={"focus":center,"mm_cap":mm if view.full else requested,"predicted":view}
	cam.global_transform=saved
	return best
