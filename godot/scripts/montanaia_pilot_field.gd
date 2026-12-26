class_name MontanaiaPilotField
extends RefCounted
## Verified source-derived 1m terrain, no procedural elevation terms.
const ROOT:="res://assets/elevation/dolomite_montanaia/"
const SIZE:=2601
static var cached:=PackedFloat32Array()
static var cached_manifest:Dictionary={}
var samples:=PackedFloat32Array()
var manifest:Dictionary={}
var loaded:=false
var status:="not loaded"
var origin:=Vector2(-1370,-467)
var datum:=1100.0
func initialize()->bool:
	if not FileAccess.file_exists(ROOT+"manifest.json") or not FileAccess.file_exists(ROOT+"montanaia_1m_f32.bin"):
		status="official terrain asset missing";return false
	if cached.is_empty():
		var value=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"manifest.json"))
		if not value is Dictionary:status="manifest shape mismatch";return false
		var shape:Array=value.get("grid_shape",[])
		if shape.size()!=2 or int(shape[0])!=SIZE or int(shape[1])!=SIZE:status="manifest shape mismatch";return false
		var compressed:=FileAccess.get_file_as_bytes(ROOT+"montanaia_1m_f32.bin")
		if FileAccess.get_sha256(ROOT+"montanaia_1m_f32.bin")!=str(value.get("compressed_sha256","")):status="compressed SHA mismatch";return false
		var raw:=compressed.decompress(SIZE*SIZE*4,FileAccess.COMPRESSION_DEFLATE)
		if raw.size()!=SIZE*SIZE*4:status="bad Float32 length";return false
		var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(raw)
		if hash.finish().hex_encode()!=str(value.get("raw_float32_sha256","")):status="Float32 SHA mismatch";return false
		cached=raw.to_float32_array();cached_manifest=value
	samples=cached;manifest=cached_manifest
	var bound:Array=manifest.game_world_bounds_xz[0]
	origin=Vector2(bound[0],bound[1]);datum=float(manifest.datum_m)
	loaded=true;status="exact decoded documented common 1m source grid";return true
func covers(p:Vector2)->bool:return p.x>=origin.x and p.x<=origin.x+2600.0 and p.y>=origin.y and p.y<=origin.y+2600.0
func absolute_height(x:float,z:float)->float:
	if not loaded:return NAN
	var u:=clampf(x-origin.x,0.0,2600.0);var v:=clampf(z-origin.y,0.0,2600.0)
	var i:=mini(floori(u),2599);var j:=mini(floori(v),2599)
	var a:=u-float(i);var b:=v-float(j);var k:=j*SIZE+i
	return lerpf(lerpf(samples[k],samples[k+1],a),lerpf(samples[k+SIZE],samples[k+SIZE+1],a),b)
func height(x:float,z:float)->float:return absolute_height(x,z)-datum
