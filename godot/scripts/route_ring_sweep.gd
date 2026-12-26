extends RefCounted
## Pure segment/plane passage for real tire center positions, conservative
## bounding radius of the carcass. Crossing in either direction is valid.
static func crossing(from:Vector3,to:Vector3,center:Vector3,normal:Vector3,inner_radius:float,tire_radius:float)->Dictionary:
	if not from.is_finite() or not to.is_finite() or normal.length_squared()<.99 or tire_radius<0.0 or inner_radius<tire_radius:return {}
	var a:float=(from-center).dot(normal)
	var b:float=(to-center).dot(normal)
	if not (a<0.0 and b>=0.0 or a>0.0 and b<=0.0):return {}
	if absf(b-a)<.00001:return {}
	var t:=clampf(-a/(b-a),0.0,1.0)
	var point:=from.lerp(to,t)
	var clearance:=inner_radius-tire_radius-(point-center).slide(normal).length()
	if clearance<0.0:return {}
	return {"t":t,"point":point,"clearance":clearance}
