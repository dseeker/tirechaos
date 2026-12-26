class_name PitonSurveyRegion
extends CalderaRegion
## Explicit native optional real Piton de la Fournaise historical analogue.
## Physical region is exact measured source domain. Outer scenic apron is
## an authored visual continuation, not another measured geographic survey.
## Heat zones and equipment are fictional game art/rules, not seismic data.
const FLAG:="--piton-survey"
const ROOT:="res://assets/caldera_piton_source/"
const CONTINUOUS_FLAG:="--piton-continuous"
const CONTINUOUS_ROOT:="res://assets/caldera_piton_continuous/"
const CONTINUOUS_HASH:="c40e40fc139256305a69fb7f448ccf669ff2a68185ef96dd959892ce41400807"
var continuous:=false
var source_art:=false
var refined_art:=false
const REFINE_FLAG:="--piton-source-art-refined"
const ART_FLAG:="--piton-source-art"
var origin_e:=SOURCE_ORIGIN_E
var origin_n:=SOURCE_ORIGIN_N
var launch_aim:=LAUNCH_AIM
var heat_zones:Array[Vector4]=[]
var milestone_points:Array[Vector2]=[]
const MANIFEST_SHA:="7ac28529c7a32624fcd5b83219a21bdd0aecb805000399dedf07f673e66e7044"
const SOURCE_ORIGIN_E:=365941.0
const SOURCE_ORIGIN_N:=7650038.0
const START:=Vector2(-12,0)
const DATUM:=1800.0
const LAUNCH_AIM:=deg_to_rad(135.0) # 225° compass, actual measured outward descent.
const PATCH_BLEND_M:=16.0
const AUTHOR_HEAT:Array[Vector4]=[
	Vector4(709,-312,60,45),
	Vector4(1459,538,18,12),
	Vector4(-471,938,22,14),
	Vector4(-1241,1038,28,16)
]
const MILESTONES:Array[Vector2]=[
	Vector2(383,-1858),Vector2(1279,-1378),Vector2(1727,702),Vector2(1087,1534),
	Vector2(703,1758),Vector2(-1121,1534),Vector2(-1761,702),Vector2(-1441,-1250)
]
var loaded:=false
var status:="unloaded"
var manifest:Dictionary={}
var fields:Array[Dictionary]=[]
var source_hashes:Dictionary={}
func configure(index:int=3)->void:
	super.configure(index)
	continuous=WorldPreviewProfile.enabled(CONTINUOUS_FLAG)
	source_art=continuous and WorldPreviewProfile.enabled(ART_FLAG)
	refined_art=source_art and WorldPreviewProfile.enabled(REFINE_FLAG)
	if continuous:
		origin_e=366042.0;origin_n=7650055.0;launch_aim=deg_to_rad(-15.0)
	var shift:=Vector2(SOURCE_ORIGIN_E-origin_e,origin_n-SOURCE_ORIGIN_N)
	for pool in AUTHOR_HEAT:heat_zones.append(Vector4(pool.x+shift.x,pool.y+shift.y,pool.z,pool.w))
	for p in MILESTONES:milestone_points.append(p+shift)
	if FileAccess.get_sha256(ROOT+"SOURCES.json")!=MANIFEST_SHA:status="missing or wrong real source manifest";return
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"SOURCES.json"))
	if not parsed is Dictionary or parsed.areas.size()!=4:status="source records missing";return
	manifest=parsed
	const IDS:Array[String]=["overview-4480m","summit-rim-256m","south-cones-256m","east-flow-256m"]
	for i in IDS.size():
		var a:Dictionary=manifest.areas[i]
		var n:=int(a.dem_n)
		if a.id!=IDS[i] or n!=(560 if i==0 else 512):status="unexpected named real source area";return
		var bytes:=FileAccess.get_file_as_bytes(ROOT+a.id+"/height.f32")
		if bytes.size()!=n*n*4 or _sha(bytes)!=str(a.height_raw_sha256):status="height source hash mismatch: "+a.id;return
		var heights:=bytes.to_float32_array()
		for value in heights:
			if not is_finite(value):status="invalid source height";return
		if FileAccess.get_sha256(ROOT+a.id+"/orthophoto.png")!=str(a.photo_png_sha256):status="photo source hash mismatch: "+a.id;return
		var b:Array=a.bbox
		# Subtract absolute coordinates in double precision before Vector2
		# conversion; large UTM northings must not lose quarter-metre samples.
		var low:=Vector2(float(b[0])-origin_e,origin_n-float(b[3]))
		var span:=Vector2(float(b[2])-float(b[0]),float(b[3])-float(b[1]))
		fields.append({"id":a.id,"rect":Rect2(low,span),"n":n,"step":float(a.dem.source_step_m),"heights":heights,"photo":ROOT+a.id+"/orthophoto.png"})
		source_hashes[a.id]=[a.height_raw_sha256,a.photo_png_sha256]
	if continuous:
		if FileAccess.get_sha256(CONTINUOUS_ROOT+"SOURCES.json")!=CONTINUOUS_HASH:status="continuous real source manifest hash mismatch";return
		var extra:Variant=JSON.parse_string(FileAccess.get_file_as_string(CONTINUOUS_ROOT+"SOURCES.json"))
		if not extra is Dictionary:status="invalid contiguous survey source";return
		var a:Dictionary=extra.area
		var n:=int(a.dem_n)
		if a.id!="continuous-crater-1024m" or n!=2048 or float(a.dem.source_step_m)!=.5:status="unexpected contiguous survey dimensions";return
		var raw:=FileAccess.get_file_as_bytes(CONTINUOUS_ROOT+"height.f32")
		if raw.size()!=n*n*4 or _sha(raw)!=str(a.height_raw_sha256):status="continuous survey height hash mismatch";return
		if FileAccess.get_sha256(CONTINUOUS_ROOT+"orthophoto.png")!=str(a.photo_png_sha256):status="continuous survey photo hash mismatch";return
		var h:=raw.to_float32_array()
		for value in h:
			if not is_finite(value):status="invalid continuous elevation";return
		var b:Array=a.bbox
		var low:=Vector2(float(b[0])-origin_e,origin_n-float(b[3]))
		var span:=Vector2(float(b[2])-float(b[0]),float(b[3])-float(b[1]))
		var rect:=Rect2(low,span)
		if span!=Vector2(1024,1024) or not rect.has_point(START):status="continuous source extent or launch invalid";return
		fields.append({"id":a.id,"rect":rect,"n":n,"step":.5,"heights":h,"photo":CONTINUOUS_ROOT+"orthophoto.png"})
		source_hashes[a.id]=[a.height_raw_sha256,a.photo_png_sha256]
	var region:Rect2=fields[0].rect
	minimum=region.position;maximum=region.end
	if dimensions()!=Vector2(4480,4480) or not fields[1].rect.has_point(START):status="invalid mapped footprint or launch";return
	radial_launch=true;coarse_spacing_m=8;fine_spacing_m=1;dense_geometry=true
	valley_y=float(manifest.areas[0].actual_height_min_m)-DATUM
	drop=height(START.x,START.y)-valley_y;finish_x=1920.
	loaded=true;status="verified exact IGN survey data; measured 8m overview and 0.5m interior patch, 1m physical tiles"
func _sha(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func enable_dense_geometry()->void:
	# Measured source field immutable; no authored procedural sub-grid noise.
	dense_geometry=true;fine_spacing_m=1
func _sample(a:Dictionary,p:Vector2)->float:
	var rect:Rect2=a.rect;var step:=float(a.step);var n:=int(a.n)
	var q:=(p-rect.position)/step-Vector2.ONE*.5
	q=q.clamp(Vector2.ZERO,Vector2.ONE*float(n-1))
	var ix:=mini(floori(q.x),n-2);var iz:=mini(floori(q.y),n-2)
	var u:=q.x-float(ix);var v:=q.y-float(iz);var h:PackedFloat32Array=a.heights
	var cell:=iz*n+ix;var v0:=h[cell];var v1:=h[cell+1];var v2:=h[cell+n]
	if u+v<=1.:return v0+(v1-v0)*u+(v2-v0)*v
	var v3:=h[cell+n+1];return v3+(v2-v3)*(1.-u)+(v1-v3)*(1.-v)
func patch_weight(p:Vector2,a:Dictionary)->float:
	var r:Rect2=a.rect
	var d:=minf(minf(p.x-r.position.x,r.end.x-p.x),minf(p.y-r.position.y,r.end.y-p.y))
	return smoothstep(0.,PATCH_BLEND_M,d)
func absolute_elevation(x:float,z:float)->float:
	if fields.is_empty():return NAN
	var p:=Vector2(x,z);var value:=_sample(fields[0],p)
	# Exact source patch interiors. The only modified source geography is
	# a continuously weighted 16m *inside* patch seam to the same IGN 8m
	# overview. Outside patch boundaries both height and slope transition
	# are continuous. No synthetic source detail or arbitrary relief.
	for i in range(fields.size()-1,0,-1):
		var a:Dictionary=fields[i];var r:Rect2=a.rect
		if r.has_point(p):
			return lerpf(value,_sample(a,p),patch_weight(p,a))
	return value
func height(x:float,z:float)->float:return absolute_elevation(x,z)-DATUM
func normal_at(x:float,z:float)->Vector3:
	var h:=.5
	return Vector3(height(x-h,z)-height(x+h,z),h*2.,height(x,z-h)-height(x,z+h)).normalized()
func geographic(p:Vector2)->Array:return [origin_e+float(p.x),origin_n-float(p.y)]
func progress_distance(p:Vector3)->float:return Vector2(p.x,p.z).distance_to(START)
func lava_signed_distance(x:float,z:float)->float:
	var d:=1e6
	for zone in heat_zones:
		var q:=(Vector2(x,z)-Vector2(zone.x,zone.y))/Vector2(zone.z,zone.w)
		d=minf(d,(q.length()-1.)*minf(zone.z,zone.w))
	return d
func route_point(distance:float,sector:int,offset:float=0.)->Vector2:
	var angle:=TAU*sector/8.-PI*.5;var axis:=Vector2.from_angle(angle)
	return START+axis*distance+axis.orthogonal()*offset
func destination(p:Vector3)->int:
	if outside(p) or p.y>height(p.x,p.z)+3.:return -1
	for i in milestone_points.size():
		if Vector2(p.x,p.z).distance_to(milestone_points[i])<75.:return i
	return -1
func destination_positions()->Array[Vector3]:
	var out:Array[Vector3]=[]
	for p in milestone_points:out.append(Vector3(p.x,height(p.x,p.y),p.y))
	return out
func visual_spacing(tile_rect:Rect2)->int:
	if continuous and fields.size()==5 and tile_rect.intersects(fields[4].rect):return 2
	return coarse_spacing_m
func source_snapshot()->Dictionary:
	var areas:Array=[]
	for a in fields:
		var r:Rect2=a.rect;areas.append({"id":a.id,"source_grid_m":a.step,"world_rect":[r.position.x,r.position.y,r.size.x,r.size.y],"source_posts":a.heights.size()})
	return {"status":status,"manifest_sha256":MANIFEST_SHA,"source_hashes":source_hashes,"real_extent_m":[4480,4480],"origin_easting_northing":[origin_e,origin_n],"continuous_source":continuous,"source_art":source_art,"refined_art":refined_art,"continuous_manifest_sha256":CONTINUOUS_HASH if continuous else "","synthetic_horizon":not continuous,"launch_easting_northing":geographic(START),"launch_absolute_elevation_m":absolute_elevation(START.x,START.y),"datum_offset_m":DATUM,"physical_grid_m":fine_spacing_m,"source_patch_inside_seam_m":PATCH_BLEND_M,"areas":areas,"authored_heat_not_survey":true,"fictional_game_on_real_source_analogue":true}
