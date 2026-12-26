extends RefCounted
## Dedicated REVIEW camera. Ref-inspired tracking composition only: no
## production camera, gameplay steering, tyre force, or artificial motion blur.
const FOCAL_MM:=40.0
const COVERAGE:=.44
var road_composition:=false
var camera_side:float=-1.0
const MAX_CLEARANCE_LIFT:=1.4
var heading:=Vector3.RIGHT
var initialized:=false

func reset(direction:Vector3)->void:
	var planar:=Vector3(direction.x,0.,direction.z)
	heading=planar.normalized() if planar.length()>.001 else Vector3.RIGHT
	initialized=true

func pose(camera:Camera3D,world:Node3D, tire:TireDeformableBody,radius:float,width:float,seconds:float,dt:float)->Dictionary:
	var p:=tire.global_position
	var v:=tire.linear_velocity
	var planar:=Vector3(v.x,0.,v.z)
	if not initialized:reset(planar)
	if planar.length()>1.:
		heading=heading.slerp(planar.normalized(),1.-exp(-clampf(dt,0.,.12)*5.5)).normalized()
	var side:=heading.cross(Vector3.UP).normalized()
	# The tyre has no front grille, so a low trailing quarter looking
	# E/SE keeps the warm actual sun and layered valley in the background.
	# Calm ten-degree angular drift keeps the tire foreground dominant.
	var angle:=deg_to_rad((20.+3.*smoothstep(0.,3.,seconds)) if road_composition else (45.+10.*smoothstep(0.,3.,seconds)))
	var coverage:=.39 if road_composition else COVERAGE
	var distance:=maxf(2.6,radius/((12./FOCAL_MM)*coverage))
	var eye:=p-heading*distance*cos(angle)+side*camera_side*distance*sin(angle)
	var ground:=float(world.call("height",eye.x,eye.z))
	eye.y=maxf(ground+maxf(.40,radius*.97),p.y-radius*.46) if road_composition else maxf(ground+maxf(.46,radius*1.10),p.y-radius*.12)
	var original_y:=eye.y
	var view_right:=(p-eye).normalized().cross(Vector3.UP).normalized()
	var focus:=p+view_right*radius*(1.00 if road_composition else 1.12)+Vector3.UP*radius*(.07 if road_composition else .35)
	# Authoritative terrain support: raise only enough to see the tyre,
	# never carve a path, move a rock or invent a foreground.
	var clearance_lift:=0.
	for i in range(1,16):
		var t:=float(i)/16.
		var q:=focus.lerp(eye,t)
		clearance_lift=maxf(clearance_lift,(float(world.call("height",q.x,q.z))+.045-q.y)/t)
	eye.y+=maxf(0.,clearance_lift)
	for i in 2:
		var ray:=PhysicsRayQueryParameters3D.create(focus,eye,1)
		var hit:Dictionary=world.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():break
		eye.y+=.30
	camera.global_position=eye
	camera.look_at(focus,Vector3.UP)
	var optical_depth:=maxf(.25,-camera.to_local(p).z)
	var lens:=camera.attributes as CameraAttributesPhysical
	if lens!=null:lens.frustum_focus_distance=optical_depth
	var envelope:=_envelope(camera,tire.global_basis,p,radius,width)
	var lift:=eye.y-original_y
	var final_ray:=PhysicsRayQueryParameters3D.create(focus,eye,1)
	var unobstructed:=world.get_world_3d().direct_space_state.intersect_ray(final_ray).is_empty()
	return {"position":LabTrace.vec(eye),"focus":LabTrace.vec(focus),"heading":LabTrace.vec(heading),"focal_mm":FOCAL_MM,"focus_m":optical_depth,"eye_ground_clearance_m":eye.y-ground,"terrain_lift_m":lift,"terrain_clear":lift<=MAX_CLEARANCE_LIFT and unobstructed,"road_composition":road_composition,"camera_side":camera_side,"envelope":envelope}

static func _envelope(camera:Camera3D,basis:Basis,center:Vector3,radius:float,width:float)->Dictionary:
	var viewport:=camera.get_viewport().get_visible_rect().size
	if viewport.x<=0. or viewport.y<=0.:return {"valid":false,"full":false}
	var b:=basis.orthonormalized()
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
	for side:float in [-1.,1.]:
		for i in 32:
			var a:=TAU*float(i)/32.
			var p:=center+b.z*width*.55*side+(b.x*cos(a)+b.y*sin(a))*radius*1.04
			if -camera.to_local(p).z<=camera.near:return {"valid":false,"full":false}
			var q:=camera.unproject_position(p)/viewport
			if not q.is_finite():return {"valid":false,"full":false}
			lo=lo.min(q);hi=hi.max(q)
	return {"valid":true,"full":lo.x>=.025 and lo.y>=.025 and hi.x<=.975 and hi.y<=.975,"bounds_uv":[lo.x,lo.y,hi.x,hi.y],"center_uv":[(lo.x+hi.x)*.5,(lo.y+hi.y)*.5],"height_fraction":hi.y-lo.y}
