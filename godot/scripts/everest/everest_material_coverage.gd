class_name EverestMaterialCoverage
extends RefCounted
## Deterministic material-region analysis of the actual 30m GLO source.
## The terrain height/collision is untouched. Vertex channels carry measured
## local shape to both near and far visual meshes, not a fictional DEM.
static func shape_at(dem:Resource,ix:int,iz:int)->Color:
	var c:float=dem.sample_vertex(ix,iz)
	var west:float=dem.sample_vertex(ix-1,iz)
	var east:float=dem.sample_vertex(ix+1,iz)
	var north:float=dem.sample_vertex(ix,iz-1)
	var south:float=dem.sample_vertex(ix,iz+1)
	var corners:=[dem.sample_vertex(ix-1,iz-1),dem.sample_vertex(ix+1,iz-1),dem.sample_vertex(ix-1,iz+1),dem.sample_vertex(ix+1,iz+1)]
	var axial:float=(west+east+north+south)*.25-c
	var diagonal:float=(corners[0]+corners[1]+corners[2]+corners[3])*.25-c
	var curv:=axial*.75+diagonal*.25
	# Positive curvature: actual concave deposition/gully. Negative:
	# source convex ridge. A separate local shape contrast channel describes
	# actual unevenness, not invented sub-resolution rock geometry.
	var concavity:=clampf(.5+curv/48.0,0.0,1.0)
	var contrast:=clampf((absf(axial)+absf(diagonal)*.35+absf((west+east)-(north+south))*.12)/25.0,0.0,1.0)
	var local_range:=clampf((maxf(maxf(west,east),maxf(north,south))-minf(minf(west,east),minf(north,south)))/95.0,0.0,1.0)
	return Color(concavity,contrast,local_range,1.0)
static func source_normal(dem:Resource,ix:int,iz:int)->Vector3:
	return Vector3(dem.sample_vertex(ix-1,iz)-dem.sample_vertex(ix+1,iz),dem.spacing_m*2.0,dem.sample_vertex(ix,iz-1)-dem.sample_vertex(ix,iz+1)).normalized()
static func hash21(p:Vector2)->float:
	var v:=Vector3(p.x,p.y,p.x)*.1031
	v=Vector3(fposmod(v.x,1.0),fposmod(v.y,1.0),fposmod(v.z,1.0))
	var d:=v.dot(Vector3(v.y,v.z,v.x)+Vector3.ONE*33.33)
	v+=Vector3.ONE*d
	return fposmod((v.x+v.y)*v.z,1.0)
static func noise2(p:Vector2)->float:
	var i:=p.floor()
	var f:=p-i
	f=f*f*(Vector2.ONE*3.0-f*2.0)
	return lerpf(lerpf(hash21(i),hash21(i+Vector2.RIGHT),f.x),lerpf(hash21(i+Vector2.DOWN),hash21(i+Vector2.ONE),f.x),f.y)
# CPU mirror of the artistic shader weights, for coverage/distribution
# metrics on the surveyed grid. Floating-point GPU hash rounding may differ;
# native screenshots are separate proof of rendered appearance.
static func weights(xz:Vector2,altitude:float,n:Vector3,shape:Color,survey_relief_visual:=false)->Dictionary:
	var slope:=1.0-n.y
	var broad:=noise2(xz/180.0)
	var weather:=noise2(xz/43.0+Vector2(13.2,7.4))
	var regional:=.64*broad+.36*weather
	var valley:=smoothstep(.48,.77,shape.r)
	var ridge:=1.0-smoothstep(.22,.51,shape.r)
	var rough:=smoothstep(.12,.70,shape.g)
	var steep:=smoothstep(.075,.40,slope)
	var wind:=smoothstep(.03,.59,Vector2(n.x,n.z).dot(Vector2(-.82,.57).normalized()))
	var moraine:=1.0-smoothstep(5550.0,6350.0,altitude)
	var high:=smoothstep(7550.0,8600.0,altitude)
	var sunward:=smoothstep(.04,.64,Vector2(n.x,n.z).dot(Vector2(-.43,.59).normalized()))
	var exposed:=clampf(steep*(.71+.28*regional)+ridge*smoothstep(.035,.22,slope)*.21+wind*rough*.14+moraine*(.30+.24*(1.0-valley))+sunward*steep*.09-valley*(1.0-steep)*.12,0.0,.97)
	if survey_relief_visual:
		var ridge_rock:=smoothstep(.055,.31,slope)*(.58+.34*rough+.08*shape.b)
		ridge_rock*=1.0-.34*valley*(1.0-steep)
		exposed=clampf(maxf(exposed,ridge_rock*(.78+.22*regional)),0.0,.97)
	var drift:=clampf(valley*(1.0-steep)*(.60+.25*regional)+(1.0-wind)*.16,0.0,.95)
	var crust:=high*wind*(.35+.65*ridge)*(1.0-exposed)
	var glacial:=smoothstep(5350.0,5900.0,altitude)*(1.0-smoothstep(7250.0,8050.0,altitude))
	glacial*=1.0-smoothstep(.095,.30,slope)
	glacial*=(.26+.74*valley)*(1.0-exposed)
	var flow_uv:=xz.rotated(.54)
	var crease_field:=noise2(flow_uv/Vector2(23.0,8.0)+Vector2(noise2(xz/60.0)*1.6,noise2(xz/47.0)*1.3))
	var fracture:=(1.0-smoothstep(.018,.055,absf(crease_field-.48)))*smoothstep(.40,.73,noise2(xz/21.0+Vector2(9.4,17.2)))
	var ice:=clampf(glacial*(.32*smoothstep(.32,.71,weather)+.34*fracture),0.0,.65)
	var scree:=clampf(.12+.26*weather+.43*moraine+.20*valley*(1.0-steep)-.16*ridge,0.0,.88)
	return {"rock":exposed,"snow":1.0-exposed,"ice":ice,"drift":drift,"crust":crust,"scree":scree}
