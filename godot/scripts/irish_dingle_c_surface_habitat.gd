class_name IrishDingleCSurfaceHabitat
extends RefCounted
## Exact same-geographic source authority for actual candidate-C terrain.
## No foreign mapped Wicklow/Dingle source, no physics or score mutations,
## no fallback on missing/ambiguous polygon coverage.
const ID:=&"irish_actual_dingle_c_habitat_review"
const ROOT:="res://assets/elevation/irish_dingle_c_habitat/"
const HEIGHT_SHA:="5cad70471c6d1da4d924805bfae7027d83ce077fecb9d624241742b257f77440"
const CLASS_SHA:="5637141d21676b2719f7a1bb95e16c995b8c607ab8fc9032964325d8c9603646"
const IDS_RAW:="daf0255ddb088284dedb18688f401cb177918297bdcc2983649dd0cbd26aa11a"
const IDS_PACK:="7f63697e1c3ab0e038284c1d2cee048aa619374be527a99308e1b9373fc26411"
const MACRO_RAW:="15305d5a5008e2ec3a586be95688e21994124c1e0e1c6fd801d2fd4a2c7b80f8"
const MACRO_PACK:="92746a18a5ed6086a1c1fb75e8c16538e8805c0b357707d3f3397a81c38cbaf1"
const MINIMUM:=Vector2(-160.,-480.)
const MAXIMUM:=Vector2(1280.,480.)
const POSTS:=Vector2i(721,481)
const MACRO_SIZE:=Vector2i(144,96)
const MACRO_FIRST_CENTER:=Vector2(-155.,-475.)
const MACRO_STEP:=10.
const PHYSICAL_GRASS:=[1,8,12,22]
var profile:IrishDingleCoherentTerrain
var oid_bytes:=PackedByteArray()
var macro:Image
var source_ok:=false
var source_failure:=""
var macro_valid:=0
var valid_polygon_posts:=0
var actual_polygon_count:=0

static func digest(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()

static func allowed(p:RegionalTerrainScale)->bool:
	return p is IrishDingleCoherentTerrain and (p as IrishDingleCoherentTerrain).actual_dingle_c_active and ExperimentalFeatures.runtime_requested(ID) and ExperimentalFeatures.unavailable_reason(ID).is_empty()

func _fail(reason:String)->bool:
	source_failure=reason;source_ok=false;oid_bytes.clear();macro=null
	return false

func _read(path:String,size:int,raw_sha:String,pack_sha:String)->PackedByteArray:
	var packed:=FileAccess.get_file_as_bytes(ROOT+path)
	if packed.is_empty() or digest(packed)!=pack_sha:return PackedByteArray()
	var raw:=packed.decompress(size,FileAccess.COMPRESSION_DEFLATE)
	return raw if raw.size()==size and digest(raw)==raw_sha else PackedByteArray()

func configure(p:IrishDingleCoherentTerrain)->bool:
	source_ok=false;source_failure="";macro_valid=0;valid_polygon_posts=0;actual_polygon_count=0;oid_bytes.clear();macro=null
	if not allowed(p):return false
	profile=p
	if p.source_height_sha!=HEIGHT_SHA or p.source_class_sha!=CLASS_SHA or p.minimum!=MINIMUM or p.maximum!=MAXIMUM:return _fail("exact C terrain authority mismatch")
	oid_bytes=_read("source_polygon_ids.bin",POSTS.x*POSTS.y*4,IDS_RAW,IDS_PACK)
	var rgba:=_read("source_macro_rgba.bin",MACRO_SIZE.x*MACRO_SIZE.y*4,MACRO_RAW,MACRO_PACK)
	if oid_bytes.is_empty() or rgba.is_empty():return _fail("exact C source package unavailable")
	var known:Dictionary={}
	for i in range(0,oid_bytes.size(),4):
		var id:=oid_bytes.decode_u32(i)
		if id>0:valid_polygon_posts+=1;known[id]=true
	actual_polygon_count=known.size()
	if valid_polygon_posts!=346797 or actual_polygon_count!=491:return _fail("source polygon ambiguity/count mismatch")
	for z in MACRO_SIZE.y:
		for x in MACRO_SIZE.x:
			var i:=(z*MACRO_SIZE.x+x)*4
			var a:=int(rgba[i+3])
			if a==0:
				if rgba[i]!=128 or rgba[i+1]!=128 or rgba[i+2]!=128:return _fail("masked macro texel not neutral")
				continue
			if a!=255:return _fail("source macro alpha not exact")
			var q:=MACRO_FIRST_CENTER+Vector2(x,z)*MACRO_STEP
			var support:=_support(q)
			if support.is_empty() or int(support.source_class) not in PHYSICAL_GRASS:return _fail("macro physical grass support mismatch")
			macro_valid+=1
	if macro_valid!=9949:return _fail("source macro coverage mismatch")
	macro=Image.create_from_data(MACRO_SIZE.x,MACRO_SIZE.y,false,Image.FORMAT_RGBA8,rgba)
	if macro==null or macro.is_empty():return _fail("source macro image missing")
	source_ok=true
	return true

func _native_id(cell:Vector2i)->int:
	if cell.x<0 or cell.x>=POSTS.x or cell.y<0 or cell.y>=POSTS.y or oid_bytes.is_empty():return 0
	# Terrain source is x-major: exactly same source post array ordering.
	return oid_bytes.decode_u32((cell.x*POSTS.y+cell.y)*4)

func _support(p:Vector2)->Dictionary:
	if profile==null or not p.is_finite() or p.x<MINIMUM.x or p.y<MINIMUM.y or p.x>=MAXIMUM.x or p.y>=MAXIMUM.y:return {}
	var cell:=Vector2i(((p-MINIMUM)*.5).floor())
	var oid:=_native_id(cell)
	if oid<=0:return {}
	var c:=profile.class_at(MINIMUM+Vector2(cell)*2.)
	for offset:Vector2i in [Vector2i(1,0),Vector2i(0,1),Vector2i.ONE]:
		var other:=cell+offset
		if _native_id(other)!=oid or profile.class_at(MINIMUM+Vector2(other)*2.)!=c:return {}
	if c<=0:return {}
	return {"source_oid":oid,"source_class":c,"cell":cell}

func source_support(p:Vector2)->Dictionary:
	return _support(p) if source_ok else {}

func source_polygon_id(p:Vector2)->int:
	return int(source_support(p).get("source_oid",0))

func source_class(p:Vector2)->int:
	return int(source_support(p).get("source_class",0))

func is_physical_grass_source(p:Vector2)->bool:
	return source_class(p) in PHYSICAL_GRASS

func exact_grass_footprint(p:Vector2,half:Vector2,yaw:float)->bool:
	var s:=source_support(p)
	if s.is_empty() or int(s.source_class) not in PHYSICAL_GRASS:return false
	var along:=Vector2.from_angle(yaw);var across:=along.orthogonal()
	# This is conservative four-native-post ownership, not a reconstruction
	# of sub-metre source polygon edges. Actual clearance enforced separately.
	for x in [-1.,0.,1.]:
		for z in [-1.,0.,1.]:
			var q:=p+along*half.x*float(x)+across*half.y*float(z)
			var r:=source_support(q)
			if r.is_empty() or int(r.source_oid)!=int(s.source_oid) or int(r.source_class)!=int(s.source_class):return false
	return true

func _field_kind(c:int)->int:
	if c in [1,12]:return 0
	if c==8:return 1
	if c==22:return 2
	return -1

func sample_field_type(p:Vector2)->Vector3:
	# The centre must be actual intended physical grass, no source hedge,
	# road, artificial surface, stream, ambiguous post or unknown fill.
	var k:=_field_kind(source_class(p))
	if k<0:return Vector3.ZERO
	var w:=Vector3.ZERO
	for x in range(-3,4):
		for z in range(-3,4):
			var q:=p+Vector2(x,z)*4.
			var kind:=_field_kind(source_class(q))
			if kind<0:continue
			w[kind]+=exp(-float(x*x+z*z)*.24)
	var total:=w.x+w.y+w.z
	return w/total if total>.00001 else Vector3.ZERO

func macro_atlas()->Image:
	return macro if source_ok else null

func macro_receipt()->Dictionary:
	return {"source_name":"actual_dingle_c","world_min":MINIMUM,"world_max":MAXIMUM,"first_center":MACRO_FIRST_CENTER,"native_size":MACRO_SIZE,"step_m":MACRO_STEP,"source_height_sha":HEIGHT_SHA,"source_class_sha":CLASS_SHA,"source_macro_sha":MACRO_RAW,"source_polygon_sha":IDS_RAW,"eligible":macro_valid,"masked":MACRO_SIZE.x*MACRO_SIZE.y-macro_valid,"source_valid_polygon_posts":valid_polygon_posts,"source_polygon_count":actual_polygon_count,"actual_new_colliders":0,"physics_or_score_writes":0} if source_ok else {}
