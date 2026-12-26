class_name DolomiteSurveyTerrain
extends DolomiteRadialTerrain
## Actual CC0 Schlern/Petz surveyed 2.5m LiDAR topography. No procedural
## terrain terms, no height compression or modifications to the summit.
## Original fictional Dolomite remains separately selectable fallback.
var field:=DolomiteSurveyField.new()
var loaded:=false
var datum_m:=900.0
var surveyed_basins:Array[Dictionary]=[]
func configure(index:int=2)->void:
	super.configure(index)
	loaded=field.initialize()
	if not loaded:return
	var manifest:=field.manifest
	datum_m=float(manifest.datum_offset_m)
	var range: Array=manifest.actual_playable_elevation_range_m
	valley_y=float(range[0])-datum_m
	drop=float(manifest.launch_absolute_elevation_m)-float(range[0])
	# Existing dense 1m streamed collision and matching mesh sample from
	# actual 2.5m bilinear source; not a claim of 1m surveyed resolution.
	enable_dense_geometry()
	coarse_spacing_m=16
	var radii:Array[float]=[]
	for row in manifest.survey_basin_candidates:
		var b:Dictionary=row.duplicate();var xy:Array=b.world_xz;b.point=Vector2(xy[0],xy[1]);surveyed_basins.append(b);radii.append(float(b.radius_m))
	radii.sort();finish_x=(radii[3]+radii[4])*.5
func height(x:float,z:float)->float:
	return field.absolute_height(x,z)-datum_m if loaded else super.height(x,z)
func absolute_elevation(x:float,z:float)->float:return field.absolute_height(x,z)
func surveyed_apron_height(p:Vector2)->float:return height(p.x,p.y)
func surveyed_apron_normal(p:Vector2)->Vector3:return normal_at(p.x,p.y)
func radius_at(a:float)->float:
	if surveyed_basins.size()!=8:return super.radius_at(a)
	var f:=fposmod(a/TAU*8.0,8.0);var i:=floori(f)
	return lerpf(float(surveyed_basins[i].radius_m),float(surveyed_basins[(i+1)%8].radius_m),f-i)
func destination_positions()->Array[Vector3]:
	if surveyed_basins.size()!=8:return super.destination_positions()
	var out:Array[Vector3]=[]
	for b in surveyed_basins:
		var p:Vector2=b.point;out.append(Vector3(p.x,height(p.x,p.y),p.y))
	return out
func destination(p:Vector3)->int:
	if not loaded:return super.destination(p)
	if outside(p) or p.y>height(p.x,p.z)+3.0:return -1
	# Independent measured lower/shelf sites are optional geographic
	# milestones, not guaranteed channels or forced end conditions.
	var best:=-1;var nearest:=INF
	for b in surveyed_basins:
		var q:Vector2=b.point;var d:=Vector2(p.x,p.z).distance_to(q)
		if d<220.0 and absolute_elevation(p.x,p.z)<float(b.absolute_elevation_m)+70.0 and d<nearest:nearest=d;best=int(b.sector)
	return best
func survey_snapshot()->Dictionary:
	var m:=field.snapshot();m["absolute_launch_elevation_m"]=datum_m+height(ORIGIN.x,ORIGIN.y);m["datum_offset_m"]=datum_m;m["source_crs"]=field.manifest.get("source_crs","");m["physical_grid_m"]=fine_spacing_m;m["world_map_m"]=[5120,5120];m["scenic_apron_is_actual_source"]=true
	return m
