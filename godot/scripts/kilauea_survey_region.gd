class_name KilaueaSurveyRegion
extends CalderaRegion
## Geographic pilot, historical July 2018 LiDAR. Terrain is real;
## gameplay heat polygons, score targets and nonphysical distant apron
## are authored, not claims about the eruption or current hazards.
const FLAG:="--kilauea-survey"
const START:=Vector2(-12,0)
const DATUM:=500.0
const AUTHORED_HAZARDS:Array[Vector4]=[
	Vector4(920,460,18,12), Vector4(800,300,17,11),
	Vector4(350,100,22,10), Vector4(450,200,16,12),
	Vector4(1300,-400,21,13), Vector4(2100,1400,24,16)
]
var field:=KilaueaSurveyField.new()
var loaded:=false
var basin_heat:KilaueaBasinHeat
func configure(index:int=3)->void:
	super.configure(index)
	loaded=field.initialize()
	if not loaded:return
	radial_launch=true
	minimum=Vector2(-612,-2100);maximum=Vector2(3388,1900)
	coarse_spacing_m=16;fine_spacing_m=2;dense_geometry=true
	valley_y=60.0;drop=height(START.x,START.y)-valley_y
	finish_x=1400.0
	if WorldPreviewProfile.enabled(KilaueaBasinHeat.FLAG):
		var candidate:=KilaueaBasinHeat.new()
		if candidate.initialize(field.raw_hash):basin_heat=candidate
		else:push_warning("Optional authored Kilauea basin heat disabled: "+candidate.status)
func enable_dense_geometry()->void:
	# The source is already 2m. No authored sub-grid noise or smoothing.
	dense_geometry=true;fine_spacing_m=2
func height(x:float,z:float)->float:return field.absolute_height(x,z)-DATUM
func absolute_elevation(x:float,z:float)->float:return field.absolute_height(x,z)
func collision_height(x:float,z:float)->float:return height(x,z)
func normal_at(x:float,z:float)->Vector3:
	var h:=.25
	return Vector3(height(x-h,z)-height(x+h,z),h*2.0,height(x,z-h)-height(x,z+h)).normalized()
func progress_distance(p:Vector3)->float:return Vector2(p.x,p.z).distance_to(START)
func lava_signed_distance(x:float,z:float)->float:
	var distance:=1e6
	for pool in AUTHORED_HAZARDS:
		var q:=(Vector2(x,z)-Vector2(pool.x,pool.y))/Vector2(pool.z,pool.w)
		distance=minf(distance,(q.length()-1.0)*minf(pool.z,pool.w))
	return minf(distance,basin_heat.distance_at(Vector2(x,z))) if basin_heat!=null else distance
func route_point(distance:float,sector:int,offset:float=0.0)->Vector2:
	# Unbiased authoring strata, not guided channels. Position must be
	# validated against actual bounds, measured terrain and occupancy.
	var a:=TAU*sector/8.-PI*.5;var axis:=Vector2.from_angle(a)
	return START+axis*distance+axis.orthogonal()*offset
# Measured interior shelf/basin milestones, not run termination.
const MILESTONES:Array[Vector2]=[Vector2(510,220),Vector2(855,350),Vector2(1010,560)]
func destination(p:Vector3)->int:
	if outside(p) or p.y>height(p.x,p.z)+3.0:return -1
	for i in MILESTONES.size():
		if Vector2(p.x,p.z).distance_to(MILESTONES[i])<60.0:return i
	return -1
func destination_positions()->Array[Vector3]:
	var out:Array[Vector3]=[]
	for p in MILESTONES:out.append(Vector3(p.x,height(p.x,p.y),p.y))
	return out
func survey_snapshot()->Dictionary:
	var out:=field.snapshot();out["world_map_m"]=[4000,4000];out["physical_grid_m"]=2;out["launch_absolute_elevation_m"]=absolute_elevation(START.x,START.y);out["datum_offset_m"]=DATUM;out["authored_heat_not_survey"]=true;out["basin_heat"]=basin_heat.snapshot() if basin_heat!=null else {};return out
