class_name HighlandSurveyExteriorField
extends RefCounted
## OS Terrain 50 measured visual-only exterior, exact decimal posts and source CRS.
const ROOT:="res://assets/elevation/highland_survey_exterior/"
var manifest:Dictionary={}
var values:=PackedFloat32Array()
var origin:=Vector2.ZERO
var datum:=70.
var status:="unloaded"
func initialize(source_hash:String)->bool:
	var m:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"manifest.json"))
	if not m is Dictionary or not m.get("all_source_valid",false) or m.matched_lidar_exact_float32_sha256!=source_hash or int(m.width)!=600 or int(m.height)!=600 or float(m.spacing_m)!=50.:status="invalid exterior manifest";return false
	manifest=m;origin=Vector2(m.origin_world_xz[0],m.origin_world_xz[1]);datum=float(m.datum_offset_m)
	var path:=ROOT+"terrain50_decimetres.bin"
	if FileAccess.get_sha256(path)!=m.compressed_sha256:status="exterior compressed checksum mismatch";return false
	var raw:=FileAccess.get_file_as_bytes(path).decompress(720000,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=720000:status="OS post decode failed";return false
	values.resize(360000)
	for i in values.size():values[i]=float(raw.decode_s16(i*2))/10.
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(values.to_byte_array())
	if h.finish().hex_encode()!=m.exact_float32_le_sha256:status="original OS Float32 checksum mismatch";values.clear();return false
	status="all 360000 original OS Terrain 50 posts verified";return true
func post(ix:int,iz:int)->float:
	if ix<0 or ix>=600 or iz<0 or iz>=600 or values.is_empty():return NAN
	return values[iz*600+ix]
func point(ix:int,iz:int)->Vector2:return origin+Vector2(ix,iz)*50.
func absolute_height(p:Vector2)->float:
	var f:Vector2=((p-origin)/50.).clamp(Vector2.ZERO,Vector2(599,599))
	var ix:=mini(floori(f.x),598);var iz:=mini(floori(f.y),598)
	return lerpf(lerpf(post(ix,iz),post(ix+1,iz),f.x-ix),lerpf(post(ix,iz+1),post(ix+1,iz+1),f.x-ix),f.y-iz)
func normal(p:Vector2)->Vector3:
	return Vector3(absolute_height(p-Vector2(50,0))-absolute_height(p+Vector2(50,0)),100.,absolute_height(p-Vector2(0,50))-absolute_height(p+Vector2(0,50))).normalized()
