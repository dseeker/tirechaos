class_name HighlandSurveyTerrain
extends RegionalTerrainScale
## Separate opt-in genuine Glen Coe vicinity measured terrain. No height
## compression, source-NoData fills, procedural bumps, or named summit claim.
const Source=preload("res://scripts/highland_survey_field.gd")
const ORIGIN:=Vector2(-12.,0.)
var field:=Source.new()
var loaded:=false
var datum_m:=70.
var basins:Array[Dictionary]=[]
func configure(index:int=1)->void:
	super.configure(index)
	loaded=field.initialize()
	if not loaded:return
	var m:=field.manifest
	var lo:Array=m.play_min_xz;var hi:Array=m.play_max_xz
	minimum=Vector2(lo[0],lo[1]);maximum=Vector2(hi[0],hi[1])
	datum_m=float(m.datum_offset_m)
	var range:Array=m.playable_post_elevation_range_m
	valley_y=float(range[0])-datum_m;drop=float(m.launch_absolute_elevation_m)-float(range[0])
	radial_launch=true
	enable_dense_geometry();coarse_spacing_m=8
	var distances:Array[float]=[]
	for row in m.survey_basin_candidates:
		var d:Dictionary=row.duplicate();var xy:Array=d.world_xz;d.point=Vector2(xy[0],xy[1]);basins.append(d);distances.append(float(d.radius_m))
	distances.sort()
	finish_x=distances[distances.size()/2] if not distances.is_empty() else 800.
func height(x:float,z:float)->float:
	return field.absolute_height(x,z)-datum_m if loaded else super.height(x,z)
func absolute_elevation(x:float,z:float)->float:return field.absolute_height(x,z)
func surveyed_apron_height(p:Vector2)->float:return height(p.x,p.y)
func surveyed_apron_normal(p:Vector2)->Vector3:return normal_at(p.x,p.y)
func surveyed_apron_bounds()->Rect2:return field.bounds()
func surveyed_apron_spacing()->float:return 8. if HighlandSurveyCliffDetail.allowed() else 12.
func highland_survey_snapshot()->Dictionary:
	var m:=field.snapshot()
	m["playable_bounds_xz"]=[minimum.x,minimum.y,maximum.x,maximum.y]
	m["physical_grid_m"]=fine_spacing_m;m["coarse_grid_m"]=coarse_spacing_m
	m["absolute_launch_elevation_m"]=datum_m+height(ORIGIN.x,ORIGIN.y)
	m["datum_offset_m"]=datum_m;m["launch_easting_northing"]=field.manifest.get("launch_easting_northing",[])
	m["exact_measured_apron_bounds"]=str(field.bounds());m["basins"]=basins
	return m
func progress_distance(p:Vector3)->float:return ORIGIN.distance_to(Vector2(p.x,p.z))
func radial_site(a:float,r:float)->Vector2:return ORIGIN+Vector2(sin(a),-cos(a))*r
func radial_limit(a:float,margin:=25.)->float:
	var d:=Vector2(sin(a),-cos(a));var lo:=minimum+Vector2.ONE*margin;var hi:=maximum-Vector2.ONE*margin
	var dx:=INF if absf(d.x)<.001 else ((hi.x-ORIGIN.x)/d.x if d.x>0. else (lo.x-ORIGIN.x)/d.x)
	var dz:=INF if absf(d.y)<.001 else ((hi.y-ORIGIN.y)/d.y if d.y>0. else (lo.y-ORIGIN.y)/d.y)
	return minf(dx,dz)
func safe_radial_site(angle:float,radius:float,min_normal:float,min_drop:float,margin:=8.)->Vector2:
	# Independently author game prop/rock positions on actual terrain
	# shelves, not on natural-play test trajectories or live tire paths.
	var launch:=height(ORIGIN.x,ORIGIN.y)
	var candidates:Array[Vector2]=[]
	for dr in [0.,-5.,5.,-12.,12.,-24.,24.]:
		for da in [0.,-.055,.055,-.12,.12,-.20,.20]:
			var r:float=maxf(7.,radius+float(dr))
			var p:=radial_site(angle+float(da),r)
			if not Rect2(minimum+Vector2.ONE*margin,dimensions()-Vector2.ONE*margin*2.).has_point(p):continue
			if height(p.x,p.y)>launch-min_drop or normal_at(p.x,p.y).y<min_normal:continue
			candidates.append(p)
			# Fixed order yields nearest intended geographic sample.
			return candidates.front()
	return Vector2.INF
func destination_positions()->Array[Vector3]:
	var out:Array[Vector3]=[]
	for b in basins:
		var p:Vector2=b.point;out.append(Vector3(p.x,height(p.x,p.y),p.y))
	return out
func destination(p:Vector3)->int:
	if outside(p) or p.y>height(p.x,p.z)+3.:return -1
	var best:=-1;var nearest:=INF
	for b in basins:
		var q:Vector2=b.point;var d:=q.distance_to(Vector2(p.x,p.z))
		if d<90. and absolute_elevation(p.x,p.z)<float(b.absolute_elevation_m)+70. and d<nearest:nearest=d;best=int(b.sector)
	return best
