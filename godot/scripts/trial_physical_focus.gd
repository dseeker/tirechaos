extends RefCounted
## Bowling/Curling only. Own a duplicate of the actual calibrated arena
## attributes while the real rolling tire is wholly visible. No camera pose,
## authored FOV, clip planes, lights, physics, or aim/result UI changes.
var original:CameraAttributes
var physical:CameraAttributesPhysical
var focus_m:=0.0
var subject_id:=0

static func allowed(requested:bool,native:bool,lens_allowed:bool,values:Dictionary,low:bool)->bool:
	return requested and native and lens_allowed and not low and not bool(values.get("reduce_motion",false)) and int(values.get("quality",2))>=2 and float(values.get("lens_strength",1.0))>.001

func release(cam:Camera3D)->void:
	if is_instance_valid(cam) and is_instance_valid(physical) and cam.attributes==physical:
		cam.attributes=original
	physical=null;original=null;focus_m=0.;subject_id=0

static func subject_depth(cam:Camera3D,body:Node3D)->Vector2:
	if not is_instance_valid(body) or not body.is_visible_in_tree():return Vector2.ZERO
	var low:=INF
	var high:=0.
	var rect:=cam.get_viewport().get_visible_rect()
	for ch in body.get_children():
		if not ch is MeshInstance3D or not ch.is_visible_in_tree() or ch.mesh==null:continue
		var a:AABB=ch.get_aabb()
		for i in range(8):
			var p:Vector3=ch.to_global(a.get_endpoint(i))
			var depth:float=-cam.to_local(p).z
			if depth<=cam.near+.04 or not rect.has_point(cam.unproject_position(p)):return Vector2.ZERO
			low=minf(low,depth);high=maxf(high,depth)
	return Vector2(low,high) if is_finite(low) and high>=low else Vector2.ZERO

func step(cam:Camera3D,stage:CameraAttributesPhysical,body:Node3D,real_dt:float,enabled:bool,strength:float)->void:
	if not enabled or not is_instance_valid(cam) or not is_instance_valid(stage) or stage.auto_exposure_enabled or cam.projection!=Camera3D.PROJECTION_PERSPECTIVE or cam.keep_aspect!=Camera3D.KEEP_HEIGHT or not is_instance_valid(body) or (cam.attributes!=null and cam.attributes!=physical):
		release(cam);return
	var d:=subject_depth(cam,body)
	if d==Vector2.ZERO:
		release(cam);return
	# Physical vertical sensor is 24mm; do not clamp the existing wide rig.
	var fov:=cam.fov
	var mm:=12./tan(deg_to_rad(fov*.5))
	var target:=2./(1./d.x+1./d.y)
	var n:=lerpf(stage.exposure_aperture,minf(4.,stage.exposure_aperture),clampf(strength,0.,1.))
	# Keep the entire real mesh depth envelope inside the thin-lens
	# estimate even when the subject moves towards the lens.
	while n<16.:
		var limits:=CinematicLens.dof_limits(mm,n,target)
		if limits.x<=d.x and (limits.y<0. or limits.y>=d.y):break
		n=minf(16.,n+.25)
	var limits:=CinematicLens.dof_limits(mm,n,target)
	if limits.x>d.x or (limits.y>=0. and limits.y<d.y):
		release(cam);return
	if physical==null:
		original=cam.attributes
		physical=stage.duplicate() as CameraAttributesPhysical
	if subject_id!=body.get_instance_id() or focus_m<=0.:
		focus_m=target
	else:
		focus_m=1./lerpf(1./focus_m,1./target,1.-exp(-clampf(real_dt,0.,.12)*10.))
		limits=CinematicLens.dof_limits(mm,n,focus_m)
		if limits.x>d.x or (limits.y>=0. and limits.y<d.y):focus_m=target
	subject_id=body.get_instance_id()
	physical.frustum_focal_length=mm
	physical.frustum_near=cam.near
	physical.frustum_far=cam.far
	physical.frustum_focus_distance=focus_m
	physical.exposure_aperture=n
	physical.exposure_shutter_speed=stage.exposure_shutter_speed*pow(stage.exposure_aperture/n,2.)
	physical.exposure_sensitivity=stage.exposure_sensitivity
	physical.exposure_multiplier=stage.exposure_multiplier
	if cam.attributes!=physical:cam.attributes=physical
