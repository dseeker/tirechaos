class_name KilaueaSurveyField
extends RefCounted
## Exact archived Float32 source. Only nine explicitly listed suspect posts
## are repaired in the runtime copy; original compressed source is immutable.
const ROOT:="res://assets/elevation/kilauea_survey/"
const SIZE:=2002
const STEP:=2.0
const FIRST:=Vector2(-614,-2102)
const SOURCE_E_N:=Vector2(259412.82,2147899.33)
static var cached_values:=PackedFloat32Array()
static var cached_manifest:Dictionary={}
static var cached_raw_hash:=""
var values:=PackedFloat32Array()
var manifest:Dictionary={}
var status:="unloaded"
var raw_hash:=""
func initialize()->bool:
	if not cached_values.is_empty():
		values=cached_values;manifest=cached_manifest;raw_hash=cached_raw_hash;status="verified cached survey";return true
	var m=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"manifest.json"))
	if not m is Dictionary or int(m.get("width",0))!=SIZE or int(m.get("height",0))!=SIZE:status="bad manifest";return false
	manifest=m
	if FileAccess.get_sha256(ROOT+"summit_float32.bin")!=str(m.compressed_sha256):status="compressed hash mismatch";return false
	var bytes:=FileAccess.get_file_as_bytes(ROOT+"summit_float32.bin").decompress(SIZE*SIZE*4,FileAccess.COMPRESSION_DEFLATE)
	if bytes.size()!=SIZE*SIZE*4:status="decoded size mismatch";return false
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(bytes);raw_hash=hash.finish().hex_encode()
	if raw_hash!=str(m.original_float32_le_sha256):status="raw hash mismatch";return false
	values=bytes.to_float32_array();bytes.clear()
	var seen:Dictionary={}
	for patch in m.exceptional_repairs:
		var i:=int(patch.index)
		if i<0 or i>=values.size() or seen.has(i) or not is_equal_approx(values[i],float(patch.raw_m)):
			values.clear();status="invalid explicit correction";return false
		seen[i]=true;values[i]=float(patch.replacement_m)
	if seen.size()!=9:values.clear();status="unexpected anomaly mask";return false
	cached_values=values;cached_manifest=manifest;cached_raw_hash=raw_hash
	status="verified exact original Float32, nine local corrected runtime posts"
	return true
func covers(p:Vector2)->bool:
	return p.x>=FIRST.x and p.y>=FIRST.y and p.x<=FIRST.x+(SIZE-1)*STEP and p.y<=FIRST.y+(SIZE-1)*STEP
func absolute_height(x:float,z:float)->float:
	if values.is_empty():return NAN
	# Triangle interpolation matching the physical streamed diagonal at every
	# original 2m post. Clamping only supports outside-map visual queries.
	var u:=clampf((x-FIRST.x)/STEP,0.0,SIZE-1.0);var v:=clampf((z-FIRST.y)/STEP,0.0,SIZE-1.0)
	var ix:=mini(floori(u),SIZE-2);var iz:=mini(floori(v),SIZE-2);var fx:=u-ix;var fz:=v-iz
	var i:=iz*SIZE+ix;var a:=values[i];var b:=values[i+1];var c:=values[i+SIZE]
	if fx+fz<=1.0:return a+(b-a)*fx+(c-a)*fz
	var d:=values[i+SIZE+1]
	return d+(c-d)*(1.0-fx)+(b-d)*(1.0-fz)
func geographic(p:Vector2)->Vector2:return Vector2(SOURCE_E_N.x+p.x,SOURCE_E_N.y-p.y)
func snapshot()->Dictionary:
	return {"status":status,"posts":values.size(),"source_resolution_m":.5,"published_overview_m":2,"original_float32_sha256":raw_hash,"explicit_corrected_posts":manifest.get("exceptional_repairs",[]).size(),"world_origin_easting_northing":[259412.82,2147899.33],"first_world_post":[FIRST.x,FIRST.y],"raw_preserved":true}
