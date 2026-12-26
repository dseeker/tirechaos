class_name DolomiteSurveyField
extends RefCounted
## Original South Tyrol 2.5m CC0 measured surface posts, lossless compressed
## offline. Full original Float32 bit hash verified once in native runtime.
const ROOT:="res://assets/elevation/dolomite_survey/"
const MANIFEST:=ROOT+"manifest.json"
const DATA:=ROOT+"schlern_lossless.bin"
static var cached_values:=PackedFloat32Array()
static var cached_manifest:Dictionary={}
static var cached_decode_ms:=0.0
var manifest:Dictionary={}
var values:=PackedFloat32Array()
var width:=0
var height_count:=0
var origin:=Vector2.ZERO
var spacing:=2.5
var decode_ms:=0.0
var status:="not loaded"
func initialize()->bool:
	if not FileAccess.file_exists(MANIFEST) or not FileAccess.file_exists(DATA):status="survey asset unavailable";return false
	if not cached_values.is_empty():
		manifest=cached_manifest;values=cached_values;decode_ms=cached_decode_ms
		_bind_metadata();status="verified cached original source";return true
	var started:=Time.get_ticks_usec()
	var m=JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not m is Dictionary or not m.get("exact_float32_reconstruction",false):status="invalid survey manifest";return false
	manifest=m;_bind_metadata()
	if width!=3361 or height_count!=3361 or not is_equal_approx(spacing,2.5):status="unsupported survey grid";return false
	if FileAccess.get_sha256(DATA)!=str(manifest.get("compressed_sha256","")):status="survey compressed checksum mismatch";return false
	var count:=width*height_count
	var expected:=count*4+int(manifest.get("float32_exceptions",0))*8
	var raw:=FileAccess.get_file_as_bytes(DATA).decompress(expected,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=expected:status="survey data decompression mismatch";return false
	var pred:=raw.slice(0,count*4).to_int32_array()
	var exceptions:=raw.slice(count*4)
	raw.clear()
	values.resize(count)
	# One in-place pass, reconstruct exact centimeter prediction. Source
	# exceptions are restored from original measured Float32 bits below.
	for y in height_count:
		var left:=0;var upper_left:=0
		var offset:=y*width
		for x in width:
			var i:=offset+x
			var above:=pred[i-width] if y>0 else 0
			var current:=pred[i]+left+above-upper_left
			pred[i]=current
			values[i]=float(current)/100.0
			left=current;upper_left=above
	pred.clear()
	for i in range(0,exceptions.size(),8):
		var index:=exceptions.decode_u32(i)
		if index>=count:status="invalid survey exception index";values.clear();return false
		values[index]=exceptions.decode_float(i+4)
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(values.to_byte_array())
	if hash.finish().hex_encode()!=str(manifest.get("original_float32_le_sha256","")):
		status="original measured Float32 checksum mismatch";values.clear();return false
	decode_ms=float(Time.get_ticks_usec()-started)/1000.0
	cached_values=values;cached_manifest=manifest;cached_decode_ms=decode_ms
	status="all original measured Float32 posts verified"
	print("DOLOMITE SURVEY SOURCE ",JSON.stringify(snapshot()))
	return true
func _bind_metadata()->void:
	width=int(manifest.get("width",0));height_count=int(manifest.get("height",0));spacing=float(manifest.get("spacing_m",2.5))
	var p:Array=manifest.get("source_world_origin_xz",[0,0]);origin=Vector2(p[0],p[1])
func covers(p:Vector2)->bool:
	return Rect2(origin,Vector2(width-1,height_count-1)*spacing+Vector2.ONE*.001).has_point(p)
func absolute_height(x:float,z:float)->float:
	# Exact bilinear interpolation between original measured posts. Clamp
	# only numerical queries beyond the documented entire map+apron domain.
	if values.is_empty():return NAN
	var u:=clampf((x-origin.x)/spacing,0.0,width-1.0);var v:=clampf((z-origin.y)/spacing,0.0,height_count-1.0)
	var ix:=mini(floori(u),width-2);var iz:=mini(floori(v),height_count-2)
	var fx:=u-float(ix);var fz:=v-float(iz);var i:=iz*width+ix
	return lerpf(lerpf(values[i],values[i+1],fx),lerpf(values[i+width],values[i+width+1],fx),fz)
func snapshot()->Dictionary:
	return {"status":status,"posts":values.size(),"source_spacing_m":spacing,"full_source_hash":manifest.get("source_sha256",""),"original_float32_hash":manifest.get("original_float32_le_sha256",""),"decode_verify_ms":decode_ms,"float32_source_memory_bytes":values.size()*4,"source_origin_xz":[origin.x,origin.y],"source_max_xz":[origin.x+(width-1)*spacing,origin.y+(height_count-1)*spacing]}
