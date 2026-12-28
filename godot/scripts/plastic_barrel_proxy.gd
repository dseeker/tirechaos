extends RefCounted
## Conservative rigid contact approximation of a locally dented steel shell.
## Pure shape construction; never modifies an actor or a physics state.
const BANDS:=8
const SIDES:=64
const MIN_CLIP:=.004
const MAX_CLIP:=.085
const BAND_OVERLAP:=.004

# Sutherland-Hodgman clipping of a convex cross-section against a measured
# dent's inward support plane. All vertices remain inside the original circle.
static func clip_polygon(poly:PackedVector2Array,normal:Vector2,support:float)->PackedVector2Array:
	var out:=PackedVector2Array()
	if poly.is_empty():return out
	var a:=poly[-1]
	var da:=a.dot(normal)-support
	for b in poly:
		var db:=b.dot(normal)-support
		if (da<=0.0)!=(db<=0.0):out.append(a.lerp(b,da/(da-db)))
		if db<=0.0:out.append(b)
		a=b;da=db
	return out

static func make_bands(radius:float,height:float,dents:Array[Dictionary])->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	var band_height:=height/float(BANDS)
	for band in BANDS:
		# Adjacent pieces overlap 8mm, avoiding exact coplanar ray/contact
		# cracks at their seam. Keep the two true end caps unchanged.
		var nominal_lo:=-height*.5+band*band_height
		var lo:=maxf(-height*.5,nominal_lo-BAND_OVERLAP)
		var hi:=minf(height*.5,nominal_lo+band_height+BAND_OVERLAP)
		var physical_height:=hi-lo
		var polygon:=PackedVector2Array()
		for k in SIDES:
			var theta:=TAU*float(k)/SIDES
			polygon.append(Vector2(cos(theta),sin(theta))*radius)
		var clipped:=false
		for patch in dents:
			# Minimum vertical influence across the complete band, excluding end
			# rims. The 75% cap deliberately under-represents the visible local
			# dent. This is not a geometric shell or a calibrated steel law.
			var spread:=.14+float(patch.width)*.14
			var vertical:=maxf(absf(lo-float(patch.y)),absf(hi-float(patch.y)))
			var end_protect:=1.-smoothstep(.41,.5,maxf(absf(lo),absf(hi)))
			var clip:=clampf(float(patch.depth)*.75*exp(-pow(vertical/spread,2.))*end_protect,0.,MAX_CLIP)
			if clip<MIN_CLIP:continue
			var angle:=float(patch.angle)
			polygon=clip_polygon(polygon,Vector2(cos(angle),sin(angle)),radius-clip)
			clipped=true
		var shape:Shape3D
		if clipped and polygon.size()>=3:
			var points:=PackedVector3Array()
			for p in polygon:
				points.append(Vector3(p.x,-physical_height*.5,p.y))
				points.append(Vector3(p.x,physical_height*.5,p.y))
			var hull:=ConvexPolygonShape3D.new();hull.points=points;hull.margin=.005;shape=hull
		else:
			# Unaffected bands retain the original curved cylinder surface.
			var cylinder:=CylinderShape3D.new();cylinder.radius=radius;cylinder.height=physical_height;shape=cylinder
		out.append({"shape":shape,"y":(lo+hi)*.5,"clipped":clipped})
	return out
