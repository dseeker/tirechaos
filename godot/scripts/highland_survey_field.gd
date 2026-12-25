class_name HighlandSurveyField
extends RefCounted
## Genuine Scottish Public Sector LiDAR Phase I DTM. Source pixel center
## spacing is exactly 0.9999944m, not rounded or resampled to game metres.
const ROOT:="res://assets/elevation/highland_survey/"
const MANIFEST:=ROOT+"manifest.json"
const DATA:=ROOT+"glencoe_lossless.bin"
static var cached_values:=PackedFloat32Array()
static var cached_manifest:Dictionary={}
static var cached_decode_ms:=0.
var manifest:Dictionary={}
var values:=PackedFloat32Array()
var width:=0
var height_count:=0
var origin_x:=0.
var origin_z:=0.
var spacing:=0.9999944
var decode_ms:=0.
var status:="unloaded"
func _bind()->void:
	width=int(manifest.get("width",0));height_count=int(manifest.get("height",0));spacing=float(manifest.get("spacing_m",0.))
	var origin:Array=manifest.get("source_world_origin_xz",[0.,0.])
	origin_x=float(origin[0]);origin_z=float(origin[1])
func initialize()->bool:
	if not FileAccess.file_exists(MANIFEST) or not FileAccess.file_exists(DATA):status="genuine survey assets unavailable";return false
	if not cached_values.is_empty():
		values=cached_values;manifest=cached_manifest;decode_ms=cached_decode_ms;_bind();status="verified cached original source";return true
	var start:=Time.get_ticks_usec()
	var m:Variant=JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not m is Dictionary or not m.get("exact_float32_reconstruction",false) or not m.get("all_source_valid",false):status="invalid source manifest";return false
	manifest=m;_bind()
	if width!=2981 or height_count!=2981 or absf(spacing-0.9999944)>1.e-10 or int(manifest.valid_posts)!=width*height_count:status="unsupported exact source grid";return false
	if FileAccess.get_sha256(DATA)!=str(manifest.compressed_sha256):status="compressed source checksum mismatch";return false
	var count:=width*height_count;var expected:=count*4+int(manifest.float32_exceptions)*8
	var raw:=FileAccess.get_file_as_bytes(DATA).decompress(expected,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=expected:status="source decompression mismatch";return false
	var pred:=raw.slice(0,count*4).to_int32_array();var exceptions:=raw.slice(count*4);raw.clear()
	values.resize(count)
	for z in height_count:
		var left:=0;var upper_left:=0;var offset:=z*width
		for x in width:
			var i:=offset+x
			var above:=pred[i-width] if z>0 else 0
			var current:=pred[i]+left+above-upper_left
			pred[i]=current;values[i]=float(current)/100.
			left=current;upper_left=above
	pred.clear()
	for i in range(0,exceptions.size(),8):
		var index:=exceptions.decode_u32(i)
		if index>=count:status="invalid exact exception index";values.clear();return false
		values[index]=exceptions.decode_float(i+4)
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(values.to_byte_array())
	if hash.finish().hex_encode()!=str(manifest.original_float32_le_sha256):status="measured Float32 bit hash mismatch";values.clear();return false
	decode_ms=float(Time.get_ticks_usec()-start)/1000.
	cached_values=values;cached_manifest=manifest;cached_decode_ms=decode_ms
	status="all original measured Float32 posts verified"
	print("HIGHLAND SURVEY ORIGINAL SOURCE ",JSON.stringify(snapshot()))
	return true
func post(row:int,col:int)->float:
	if row<0 or row>=height_count or col<0 or col>=width or values.is_empty():return NAN
	return values[row*width+col]
func absolute_height(x:float,z:float)->float:
	if values.is_empty():return NAN
	# Clamp only numerical edge/normal queries, never extend the physical
	# or rendered map beyond explicit measured rectangular source bounds.
	var u:=clampf((x-origin_x)/spacing,0.,width-1.);var v:=clampf((z-origin_z)/spacing,0.,height_count-1.)
	var ix:=mini(floori(u),width-2);var iz:=mini(floori(v),height_count-2)
	var fx:=u-ix;var fz:=v-iz;var i:=iz*width+ix
	return lerpf(lerpf(values[i],values[i+1],fx),lerpf(values[i+width],values[i+width+1],fx),fz)
func bounds()->Rect2:
	return Rect2(Vector2(origin_x,origin_z),Vector2((width-1)*spacing,(height_count-1)*spacing))
func snapshot()->Dictionary:
	return {"status":status,"posts":values.size(),"source_spacing_m":spacing,"source_crs":manifest.get("source_crs",""),"full_source_hash":manifest.get("source_sha256",""),"crop_hash":manifest.get("crop_sha256",""),"original_float32_hash":manifest.get("original_float32_le_sha256",""),"decode_verify_ms":decode_ms,"float32_source_memory_bytes":values.size()*4,"source_world_min_xz":[origin_x,origin_z],"source_world_max_xz":[origin_x+(width-1)*spacing,origin_z+(height_count-1)*spacing]}
