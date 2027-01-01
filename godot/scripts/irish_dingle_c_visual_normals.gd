class_name IrishDingleCVisualNormals
extends RefCounted
## Visual-only native OPW2m coherent source gradients. Physical source height,
## physical normal, actual collision and camera/score state are never modified.
const FLAG:=&"irish_actual_dingle_c_visual_normals"
const ROOT:="res://assets/elevation/irish_dingle_c_visual_normals/"
const RAW_SHA:="1ef5ebe5f406399605a46da895be31eece8b0fa49652daa9e99d443a4c3643a7"
const PACK_SHA:="266688021614fd9555e55d3ede94ec766f0ba0a7faf6434dbbcab78cdc7209e7"
const RAW_BYTES:=1131632
const ATLAS_VALUES:=374*375*2
const RING_VALUES:=2408
const PHYSICAL_MIN:=Vector2(-160,-480)
const PHYSICAL_MAX:=Vector2(1280,480)
const EXPANDED_MIN:=Vector2(-162,-482)
const APRON_MIN:=Vector2(-1376,-1552)
var source_ok:=false
var source_sha:=""
var gradients:=PackedFloat32Array()
var ring:=PackedFloat32Array()
var native_heights:=PackedFloat32Array()
static func _digest(bytes:PackedByteArray)->String:
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(bytes);return ctx.finish().hex_encode()
func configure(source_height_sha:String,source_apron_sha:String,heights:PackedFloat32Array)->bool:
	if heights.size()!=721*481:return false
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"manifest.json"))
	if not parsed is Dictionary or parsed.get("source_actual_height_sha256","")!=source_height_sha or parsed.get("source_actual_apron_sha256","")!=source_apron_sha or parsed.get("raw_sha256","")!=RAW_SHA:return false
	var compressed:=PackedByteArray()
	for chunk:Dictionary in parsed.chunks:
		var path:=ROOT+str(chunk.file)
		if FileAccess.get_sha256(path)!=str(chunk.sha256):return false
		var bytes:=FileAccess.get_file_as_bytes(path)
		if bytes.size()!=int(chunk.bytes):return false
		compressed.append_array(bytes)
	if _digest(compressed)!=PACK_SHA:return false
	var raw:=compressed.decompress(RAW_BYTES,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=RAW_BYTES or _digest(raw)!=RAW_SHA:return false
	var all_values:=raw.to_float32_array();if all_values.size()!=ATLAS_VALUES+RING_VALUES:return false
	gradients=all_values.slice(0,ATLAS_VALUES);ring=all_values.slice(ATLAS_VALUES);native_heights=heights
	source_ok=true;source_sha=RAW_SHA;return true
func _native_post(i:int,j:int)->float:
	# Expanded source native 2m ring, row order exact in manifest. Existing
	# physical h array is only read and never altered.
	if j==0:return ring[i]
	if j==482:return ring[723+i]
	if i==0:return ring[1446+j-1]
	if i==722:return ring[1927+j-1]
	return native_heights[(i-1)*481+j-1]
func _native_height(p:Vector2)->float:
	var q:=((p-EXPANDED_MIN)/2.0).clamp(Vector2.ZERO,Vector2(722,482))
	var i:=mini(floori(q.x),721);var j:=mini(floori(q.y),481);var u:=q.x-i;var v:=q.y-j
	var a:=_native_post(i,j);var b:=_native_post(i+1,j);var c:=_native_post(i,j+1);var d:=_native_post(i+1,j+1)
	if u+v<=1.0:return a+(b-a)*u+(c-a)*v
	return d+(c-d)*(1.0-u)+(b-d)*(1.0-v)
func _gradient_post(i:int,j:int)->Vector2:
	var k:=(i*375+j)*2
	return Vector2(gradients[k],gradients[k+1])
func atlas_normal_at(p:Vector2)->Vector3:
	var q:=((p-APRON_MIN)/8.0).clamp(Vector2.ZERO,Vector2(373,374))
	var i:=mini(floori(q.x),372);var j:=mini(floori(q.y),373);var u:=q.x-i;var v:=q.y-j
	var a:=_gradient_post(i,j);var b:=_gradient_post(i+1,j);var c:=_gradient_post(i,j+1);var d:=_gradient_post(i+1,j+1)
	var g:=a+(b-a)*u+(c-a)*v if u+v<=1.0 else d+(c-d)*(1.0-u)+(b-d)*(1.0-v)
	return Vector3(g.x,4.0,g.y).normalized()
func visual_normal_at(p:Vector2)->Vector3:
	if p.x>=PHYSICAL_MIN.x and p.x<=PHYSICAL_MAX.x and p.y>=PHYSICAL_MIN.y and p.y<=PHYSICAL_MAX.y:
		return Vector3(_native_height(p-Vector2(2,0))-_native_height(p+Vector2(2,0)),4.0,_native_height(p-Vector2(0,2))-_native_height(p+Vector2(0,2))).normalized()
	return atlas_normal_at(p)
