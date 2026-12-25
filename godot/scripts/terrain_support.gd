class_name TerrainSupport
extends RefCounted
## Physical structure support on existing heightfield (never alter the DEM).
## The returned envelope samples the entire oriented footprint, not just its
## center/corners. Optional second/third queries keep static foundations valid
## for the coarse and detailed physical heightfield streaming representations.
const SPACING:=.35
const EMBED_M:=.22
const CAP_M:=.10
static func range_at(center:Vector2,size:Vector2,yaw:float,current:Callable,alternate:Callable=Callable(),survey:Callable=Callable())->Dictionary:
	var nx:=maxi(1,ceili(size.x/SPACING));var nz:=maxi(1,ceili(size.y/SPACING))
	var low:=INF;var high:=-INF;var count:=0
	var basis:=Basis(Vector3.UP,yaw)
	for ix in nx+1:
		for iz in nz+1:
			var p:=basis*Vector3((float(ix)/nx-.5)*size.x,0,(float(iz)/nz-.5)*size.y)
			var q:=center+Vector2(p.x,p.z)
			var h:=float(current.call(q.x,q.y))
			if is_finite(h):low=minf(low,h);high=maxf(high,h);count+=1
			if alternate.is_valid():
				var a:=float(alternate.call(q.x,q.y))
				if is_finite(a):low=minf(low,a);high=maxf(high,a)
			if survey.is_valid():
				var a:=float(survey.call(q.x,q.y))
				if is_finite(a):low=minf(low,a);high=maxf(high,a)
	if not is_finite(low) or not is_finite(high):
		var h:=float(current.call(center.x,center.y));low=h;high=h
	return {"low":low,"high":high,"bottom":low-EMBED_M,"top":high+CAP_M,"samples":count,"size":size,"yaw":yaw}
static func post(center:Vector2,width:float,depth:float,top:float,height_query:Callable)->Dictionary:
	var env:=range_at(center,Vector2(width,depth),0.0,height_query)
	# For tiny supports the local grid has a negligible sampling error. Keep
	# top at actual specified roof/rail/pole datum; original width unchanged.
	var bottom:float=env.low-.08
	var h:=maxf(.08,top-bottom)
	return {"size":Vector3(width,h,depth),"position":Vector3(center.x,bottom+h*.5,center.y),"bottom":bottom,"top":top,"terrain_low":env.low,"terrain_high":env.high}
