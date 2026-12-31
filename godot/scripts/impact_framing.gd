extends RefCounted
## Camera-only fit for the real tire's oriented outer cylinder. No body,
## collision, score or trajectory writes. Normalized viewport coordinates.
const SAFE:=Rect2(.045,.055,.91,.89)
const STEPS:=24

static func projected(camera:Camera3D,center:Vector3,basis:Basis,radius:float,width:float)->Dictionary:
	var viewport:=camera.get_viewport().get_visible_rect().size
	if viewport.x<=0. or viewport.y<=0.:return {"valid":false,"bounds":Rect2(),"full":false}
	var b:=basis.orthonormalized()
	var r:=maxf(.08,radius)*1.045 # covers sampled circumference and small carcass deflection
	var half_width:=maxf(.025,width*.55)
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
	for side:float in [-1.,1.]:
		for i in STEPS:
			var a:=TAU*float(i)/STEPS
			var p:=center+b.z*half_width*side+(b.x*cos(a)+b.y*sin(a))*r
			if -camera.to_local(p).z<=camera.near*1.03:return {"valid":false,"bounds":Rect2(),"full":false}
			var q:=camera.unproject_position(p)/viewport
			if not q.is_finite():return {"valid":false,"bounds":Rect2(),"full":false}
			lo=lo.min(q);hi=hi.max(q)
	var bounds:=Rect2(lo,hi-lo)
	return {"valid":true,"bounds":bounds,"full":SAFE.encloses(bounds)}

static func _aim(camera:Camera3D,focus:Vector3)->void:
	var direction:=focus-camera.global_position
	if direction.length()<=.05:return
	camera.look_at(focus,Vector3.UP if absf(direction.normalized().dot(Vector3.UP))<.995 else Vector3.FORWARD)

# Actual target/fragment mesh bounds are supplied as world points by the
# camera-only director. The tire's existing oriented cylinder fit remains.
static func projected_points(camera:Camera3D,points:Array[Vector3])->Dictionary:
	var viewport:=camera.get_viewport().get_visible_rect().size
	if viewport.x<=0. or viewport.y<=0. or points.is_empty():return {"valid":false,"bounds":Rect2(),"full":false}
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
	for p in points:
		if -camera.to_local(p).z<=camera.near*1.03:return {"valid":false,"bounds":Rect2(),"full":false}
		var uv:=camera.unproject_position(p)/viewport
		if not uv.is_finite():return {"valid":false,"bounds":Rect2(),"full":false}
		lo=lo.min(uv);hi=hi.max(uv)
	var bounds:=Rect2(lo,hi-lo)
	return {"valid":true,"bounds":bounds,"full":SAFE.encloses(bounds)}

static func projected_pair(camera:Camera3D,center:Vector3,basis:Basis,radius:float,width:float,points:Array[Vector3])->Dictionary:
	var tire:=projected(camera,center,basis,radius,width)
	var target:=projected_points(camera,points)
	var valid:bool=tire.valid and target.valid
	var bounds:Rect2=tire.bounds.merge(target.bounds) if valid else Rect2()
	return {"valid":valid,"bounds":bounds,"full":valid and SAFE.encloses(bounds),"whole_tire_clear":tire.full,"whole_target_clear":target.full}

static func fit_pair(camera:Camera3D,focus:Vector3,center:Vector3,basis:Basis,radius:float,width:float,points:Array[Vector3],lens:CinematicLens)->Dictionary:
	var state:=projected_pair(camera,center,basis,radius,width,points)
	var original_focus:=focus
	var original_mm:=lens.focal_mm
	if not state.full and not points.is_empty():
		var lo:=Vector3(INF,INF,INF);var hi:=Vector3(-INF,-INF,-INF)
		for point in points:lo=lo.min(point);hi=hi.max(point)
		var pair_center:=center.lerp((lo+hi)*.5,.5)
		_aim(camera,pair_center)
		state=projected_pair(camera,center,basis,radius,width,points)
		if state.full:
			var low:=0.;var high:=1.
			for i in 7:
				var t:=(low+high)*.5
				_aim(camera,original_focus.lerp(pair_center,t))
				if projected_pair(camera,center,basis,radius,width,points).full:high=t
				else:low=t
			focus=original_focus.lerp(pair_center,high);_aim(camera,focus)
		else:
			focus=pair_center
			for i in 2:
				if not state.valid:break
				var bounds:Rect2=state.bounds
				var half_x:=maxf(absf(bounds.position.x-.5),absf(bounds.end.x-.5))
				var half_y:=maxf(absf(bounds.position.y-.5),absf(bounds.end.y-.5))
				var ratio:=minf(SAFE.size.x*.5/maxf(.001,half_x),SAFE.size.y*.5/maxf(.001,half_y))
				if ratio>=1.:break
				# Keep close-pair minimum 28mm; if the actual pair still
				# cannot be contained, the director releases the pair.
				lens.fit_focal_cap(maxf(28.,lens.focal_mm*ratio*.985))
				camera.fov=lens.fov_degrees()
				state=projected_pair(camera,center,basis,radius,width,points)
				if state.full:break
		state=projected_pair(camera,center,basis,radius,width,points)
	var rect:Rect2=state.bounds
	return {"focus":focus,"whole_tire_clear":state.whole_tire_clear,"whole_target_clear":state.whole_target_clear,"whole_pair_clear":state.full,"projection_valid":state.valid,"bounds_uv":[rect.position.x,rect.position.y,rect.end.x,rect.end.y],"aim_correction_m":focus.distance_to(original_focus),"focal_before_mm":original_mm,"focal_after_mm":lens.focal_mm}

static func fit(camera:Camera3D,focus:Vector3,center:Vector3,basis:Basis,radius:float,width:float,lens:CinematicLens)->Dictionary:
	var state:=projected(camera,center,basis,radius,width)
	var original_focus:=focus
	var original_mm:=lens.focal_mm
	if not state.full:
		# Preserve the director's composition and optical choice where a
		# small pan solves the crop. Find the closest safe aim, not a snap
		# to the centre or a blanket wide-angle fallback.
		_aim(camera,center)
		var centered:=projected(camera,center,basis,radius,width)
		if centered.full:
			var low:=0.;var high:=1.
			for i in 7:
				var t:=(low+high)*.5
				_aim(camera,original_focus.lerp(center,t))
				if projected(camera,center,basis,radius,width).full:high=t
				else:low=t
			focus=original_focus.lerp(center,high)
			_aim(camera,focus)
		else:
			focus=center
			# Only when recentering cannot contain the tire, reduce focal
			# length by the measured oversize ratio. Never change exposure.
			# A second measured projection handles perspective near the eye.
			for i in 2:
				if not centered.valid:break
				var bounds:Rect2=centered.bounds
				var half_x:=maxf(absf(bounds.position.x-.5),absf(bounds.end.x-.5))
				var half_y:=maxf(absf(bounds.position.y-.5),absf(bounds.end.y-.5))
				var ratio:=minf(SAFE.size.x*.5/maxf(.001,half_x),SAFE.size.y*.5/maxf(.001,half_y))
				if ratio>=1.:break
				lens.fit_focal_cap(lens.focal_mm*ratio*.985)
				camera.fov=lens.fov_degrees()
				centered=projected(camera,center,basis,radius,width)
				if centered.full:break
		state=projected(camera,center,basis,radius,width)
	var rect:Rect2=state.bounds
	return {"focus":focus,"whole_tire_clear":state.full,"projection_valid":state.valid,"bounds_uv":[rect.position.x,rect.position.y,rect.end.x,rect.end.y],"aim_correction_m":focus.distance_to(original_focus),"focal_before_mm":original_mm,"focal_after_mm":lens.focal_mm}
