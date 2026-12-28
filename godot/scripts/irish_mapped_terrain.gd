class_name IrishMappedTerrain
extends RegionalTerrainScale
## Real 30m GLO30 DSM, mapped 2018 land cover. No ground survey claim.
const ROOT="res://assets/elevation/irish_mapped/"
const SOURCE_MIN=Vector2(-2702,-330)
const SOURCE_MAX=Vector2(298,2670)
const START=Vector2(-12,0)
const LAUNCH_AIM=deg_to_rad(117.734516)
var loaded:=false
var manifest:Dictionary={}
var posts:PackedFloat32Array
var classes:PackedByteArray
var weight_bytes:PackedByteArray
var outer_preview:Variant=null
func configure(_index:int=0)->void:
	stage=0;radial_launch=true
	minimum=Vector2(-2642,-270);maximum=Vector2(238,2610)
	finish_x=900.0;drop=135.2;valley_y=32.0
	coarse_noise.seed=13628;coarse_noise.frequency=.007
	if not FileAccess.file_exists(ROOT+"manifest.json"):return
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"manifest.json"))
	if not parsed is Dictionary:return
	manifest=parsed
	posts=_read("height.bin",40000).to_float32_array()
	classes=_read("classes.bin",2250000)
	weight_bytes=_read("weights.bin",9000000)
	loaded=posts.size()==10000 and classes.size()==2250000 and weight_bytes.size()==9000000
	outer_preview=preload("res://scripts/irish_measured_outer_visual.gd").try_load(self) if loaded else null
func _read(name:String,length:int)->PackedByteArray:
	var compressed:=FileAccess.get_file_as_bytes(ROOT+name)
	if compressed.is_empty() or not manifest.has("files") or not manifest.files.has(name):return PackedByteArray()
	if _sha(compressed)!=manifest.files[name].sha256:return PackedByteArray()
	var raw:=compressed.decompress(length,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=length or _sha(raw)!=manifest.files[name].raw_sha256:return PackedByteArray()
	return raw
func _sha(data:PackedByteArray)->String:
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(data);return ctx.finish().hex_encode()
func absolute_elevation(x:float,z:float)->float:
	if posts.is_empty():return 232.0
	var q:=((Vector2(x,z)-SOURCE_MIN-Vector2.ONE*15.0)/30.0).clamp(Vector2.ZERO,Vector2.ONE*99.0)
	var a:=Vector2i(q.floor());var b:=Vector2i(mini(99,a.x+1),mini(99,a.y+1))
	return lerpf(lerpf(posts[a.y*100+a.x],posts[a.y*100+b.x],q.x-a.x),lerpf(posts[b.y*100+a.x],posts[b.y*100+b.x],q.x-a.x),q.y-a.y)
func height(x:float,z:float)->float:
	return absolute_elevation(x,z)-200.0+authored_micro_relief(x,z,.018)
func class_at(p:Vector2)->int:
	if classes.is_empty() or not Rect2(SOURCE_MIN,SOURCE_MAX-SOURCE_MIN).has_point(p):return 0
	var cell:=Vector2i(((p-SOURCE_MIN)/2.0).floor())
	return classes[cell.y*1500+cell.x]
func open_site(p:Vector2)->bool:
	return class_at(p) in [1,2,3,4] and Rect2(minimum+Vector2.ONE*8,dimensions()-Vector2.ONE*16).has_point(p)
func surface_kind(x:float,z:float)->String:
	return "DIRT" if class_at(Vector2(x,z)) in [12,13,14,15,16,20,21,22] else "GRASS"
func progress_distance(p:Vector3)->float:
	return Vector2(p.x+12.0,p.z).length()
# Three low open-grass source locations selected by measured elevation,
# one in each downhill bearing sector. They are optional observation
# zones, never gates, finish lines, or modifications to the relief.
const LOW_FIELDS=[Vector2(103,1785),Vector2(-1157,1335),Vector2(-1457,1065)]
func destination(p:Vector3)->int:
	if p.y>height(p.x,p.z)+3.0:return -1
	for i in LOW_FIELDS.size():
		if Vector2(p.x,p.z).distance_to(LOW_FIELDS[i])<85.0:return i
	return -1
func destination_positions()->Array[Vector3]:
	var points:Array[Vector3]=[]
	for q in LOW_FIELDS:points.append(Vector3(q.x,height(q.x,q.y),q.y))
	return points
func surveyed_apron_height(p:Vector2)->float:
	if outer_preview!=null:return outer_preview.visual_height(p,self)
	# The measured 60m margin beyond the playable region is retained.
	# Outside the source survey envelope, blend to explicitly authored,
	# visual-only scenic relief; never claim coverage beyond the DSM.
	var q:=p.clamp(SOURCE_MIN+Vector2.ONE*15.0,SOURCE_MAX-Vector2.ONE*15.0)
	var d:=p.distance_to(q)
	var h:=height(q.x,q.y)
	return lerpf(h,ScenicTerrainApron.distal_height(p,self),smoothstep(70.0,1040.0,d))
func surveyed_apron_normal(p:Vector2)->Vector3:
	return Vector3(surveyed_apron_height(p-Vector2(2,0))-surveyed_apron_height(p+Vector2(2,0)),4.0,surveyed_apron_height(p-Vector2(0,2))-surveyed_apron_height(p+Vector2(0,2))).normalized()

func surveyed_apron_bounds()->Rect2:
	# OFF returns the original ScenicTerrainApron exact footprint.
	return outer_preview.measured_bounds() if outer_preview!=null else Rect2(minimum-Vector2.ONE*ScenicTerrainApron.EXTRA_M,dimensions()+Vector2.ONE*ScenicTerrainApron.EXTRA_M*2.0)
func surveyed_apron_spacing()->float:
	# Existing surveyed apron default was 40m; measured candidate uses 30m.
	return 30.0 if outer_preview!=null else 40.0
