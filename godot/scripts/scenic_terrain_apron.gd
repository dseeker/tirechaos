class_name ScenicTerrainApron
extends RefCounted
## Visual-only continuation beyond a designed regional map. The original
## playable terrain formula is never evaluated beyond its prescribed domain.
## Physical height, collision, bounds, terrain queries and route remain intact.
const EXTRA_M:=1600.0
const OUTER_STEP_M:=80.0
const TRANSITION_M:=1040.0
static func dingle_active(profile:RegionalTerrainScale)->bool:
	return profile is IrishRegionalTerrain and profile.dingle_apron_active
static func dingle_layered_active(profile:RegionalTerrainScale)->bool:
	return dingle_active(profile) and profile.dingle_layered_apron_active
static func clamped_point(p:Vector2,profile:RegionalTerrainScale)->Vector2:
	return p.clamp(profile.minimum,profile.maximum)
static func distal_height(p:Vector2,profile:RegionalTerrainScale)->float:
	# Restrained coherent ridges over kilometres, not an outer rising bowl.
	# Radial Caldera cap deliberately <230m for terrain outside its playfield.
	var hills:float=pow(maxf(0.0,profile.coarse_noise.get_noise_2d(p.x*.31,p.y*.31)+.33),2.0)
	var wave:=sin(p.x*.0014+p.y*.0011)
	match profile.stage:
		0:return clampf(profile.valley_y+12.0+42.0*hills+8.0*wave,5.0,75.0)
		1:return clampf(profile.valley_y+23.0+88.0*hills+12.0*wave,18.0,155.0)
		2:return clampf(profile.valley_y+50.0+125.0*hills+22.0*wave,30.0,250.0)
		3:return clampf(profile.valley_y+45.0+180.0*hills+17.0*wave,30.0,230.0)
		_:return clampf(profile.valley_y+25.0+80.0*hills+12.0*wave,12.0,180.0)
# Only the wider visual source uses a tangential diffusion of the exact
# measured playable edge into the outer apron. It is not a physical height
# edit. Increasing source footprint along the boundary prevents extruded
# inherited edge bumps becoming distant ribbons/artificial walls.
static func _layered_apron_continuation(q:Vector2,inward:Vector2,d:float,profile:RegionalTerrainScale,original:float)->float:
	var mix:=smoothstep(0.,64.,d)*(1.-smoothstep(300.,720.,d))
	if mix<=0.:return original
	var tangent:=inward.orthogonal();var radius:=minf(d*1.1,128.)
	var total:=0.;const W=[1.,4.,6.,4.,1.]
	for k in range(-2,3):
		var edge_q:=clamped_point(q+tangent*(float(k)*radius*.5),profile)
		var y:=profile.height(edge_q.x,edge_q.y)
		var inside:=clamped_point(edge_q+inward*12.,profile)
		var slope:=clampf((y-profile.height(inside.x,inside.y))/maxf(edge_q.distance_to(inside),.1),-.22,.22)
		total+=float(W[k+2])*(y+slope*minf(d,90.)*exp(-d/180.))
	return lerpf(original,total/16.,mix)
static func height(p:Vector2,profile:RegionalTerrainScale)->float:
	# A geographic pilot already covers the complete real apron. Unlike
	# fictional profiles, do not synthesize or blend terrain outside play.
	if profile.has_method("surveyed_apron_height"):return float(profile.call("surveyed_apron_height",p))
	var q:=clamped_point(p,profile)
	var d:=p.distance_to(q)
	var edge:=profile.height(q.x,q.y)
	if d<.00001:return edge
	# Short, bounded continuation of the actual boundary's local outward
	# slope. The sample is ALWAYS inside the playable domain, even corners.
	var inward:Vector2=(q-p).normalized()
	var inside:=clamped_point(q+inward*12.0,profile)
	var slope:=clampf((edge-profile.height(inside.x,inside.y))/maxf(q.distance_to(inside),.1),-.22,.22)
	var apron:=edge+slope*minf(d,90.0)*exp(-d/180.0)
	if dingle_layered_active(profile):apron=_layered_apron_continuation(q,inward,d,profile,apron)
	if dingle_active(profile):
		var dingle_height:float=profile.dingle_layered_apron_field.transition_height(p,d) if dingle_layered_active(profile) else profile.dingle_apron_field.height(p)
		# Every valid visual ring post has complete source coverage. Finite
		# fallback is fail-safe outside that declared ring, never a fake DEM.
		if is_finite(dingle_height):
			var transition:float=IrishDingleLayeredUplands.TRANSITION_M if dingle_layered_active(profile) else IrishDingleApron.TRANSITION
			if d>=transition:return dingle_height
			return lerpf(apron,dingle_height,smoothstep(0.,transition,d))
	var blend:=smoothstep(0.0,TRANSITION_M,d)
	return lerpf(apron,distal_height(p,profile),blend)
static func _boundary_normal(q:Vector2,profile:RegionalTerrainScale)->Vector3:
	# One-sided finite difference at the physical boundary, without sampling
	# any part of the unbounded profile outside the map.
	var a:=clamped_point(q-Vector2(.25,0),profile);var b:=clamped_point(q+Vector2(.25,0),profile)
	var c:=clamped_point(q-Vector2(0,.25),profile);var d:=clamped_point(q+Vector2(0,.25),profile)
	var sx:float=(profile.height(b.x,b.y)-profile.height(a.x,a.y))/maxf(.001,b.x-a.x)
	var sz:float=(profile.height(d.x,d.y)-profile.height(c.x,c.y))/maxf(.001,d.y-c.y)
	return Vector3(-sx,1.0,-sz).normalized()
static func normal(p:Vector2,profile:RegionalTerrainScale)->Vector3:
	if profile.has_method("surveyed_apron_normal"):return profile.call("surveyed_apron_normal",p)
	var q:=clamped_point(p,profile);var d:=p.distance_to(q)
	var edge_normal:=_boundary_normal(q,profile)
	if d<.00001:return edge_normal
	const STEP:=2.0
	var derived:=Vector3(height(p-Vector2(STEP,0),profile)-height(p+Vector2(STEP,0),profile),STEP*2.0,height(p-Vector2(0,STEP),profile)-height(p+Vector2(0,STEP),profile)).normalized()
	return edge_normal.lerp(derived,smoothstep(0.0,65.0,d)).normalized()
# Keep ordinary profiles' exact old ring; an opt-in surveyed profile may
# define its measured rectangular extent rather than invent outside data.
static func bounds(profile:RegionalTerrainScale)->Rect2:
	if profile.has_method("surveyed_apron_bounds"):return profile.call("surveyed_apron_bounds")
	var extra:float=IrishDingleLayeredUplands.EXTRA_M if dingle_layered_active(profile) else EXTRA_M
	return Rect2(profile.minimum-Vector2.ONE*extra,profile.dimensions()+Vector2.ONE*extra*2.0)
static func axis(lo:float,hi:float,inner_step:float,outer_step:float=OUTER_STEP_M,outer_lo:float=NAN,outer_hi:float=NAN)->Dictionary:
	var outside_low:=PackedFloat32Array();var inside:=PackedFloat32Array();var outside_high:=PackedFloat32Array()
	if not is_finite(outer_lo):outer_lo=lo-EXTRA_M
	if not is_finite(outer_hi):outer_hi=hi+EXTRA_M
	var low_count:=maxi(1,ceili((lo-outer_lo)/outer_step))
	var high_count:=maxi(1,ceili((outer_hi-hi)/outer_step))
	var inner_count:=ceili((hi-lo)/inner_step)
	for i in low_count+1:outside_low.append(lerpf(outer_lo,lo,float(i)/low_count))
	for i in high_count+1:outside_high.append(lerpf(hi,outer_hi,float(i)/high_count))
	for i in inner_count+1:inside.append(lerpf(lo,hi,float(i)/inner_count))
	var full:PackedFloat32Array=outside_low.slice(0,outside_low.size()-1)
	full.append_array(inside);full.append_array(outside_high.slice(1))
	return {"low":outside_low,"inside":inside,"high":outside_high,"full":full}
