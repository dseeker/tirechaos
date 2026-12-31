class_name IrishDingleLayeredUplands
extends RefCounted
## Visual-only surrounding real inland Dingle uplands, complete native
## GLO30 data. The fictional playable map is unchanged. Geographic source
## orientation is 180 degrees at local horizontal 1:1, no synthetic hills,
## no missing data, and the same restrained vertical gain as old skyline.
const ASSET:="res://assets/elevation/irish_dingle_layered_uplands/dingle_layered_uplands.tres"
const WIDTH:=233
const HEIGHT:=227
const SOURCE_SHA:="0b50a4df4ccda1042d3acd63b95399e51d8480a77437775efd96687bdeb10a64"
const SOURCE_CENTER_UV:=Vector2(116.,113.)
const SOURCE_CENTER_LAT:=52.19444444444445
const SOURCE_CENTER_LON:=-10.235
const NATIVE_X_M:=30.9085210754285
const NATIVE_Z_M:=28.5041208478055
const WORLD_CENTER:=Vector2(560.,0.)
const EXTRA_M:=2624.
const TRANSITION_M:=960.
const GAIN:=.55
const OFFSET:=8.
var values:=PackedFloat32Array()
var transition_filtered:=PackedFloat32Array()
var source_sha:=""
static func allowed()->bool:
	return ExperimentalFeatures.runtime_requested(&"irish_dingle_layered_uplands") and ExperimentalFeatures.unavailable_reason(&"irish_dingle_layered_uplands").is_empty()
func configure()->bool:
	var r:=ResourceLoader.load(ASSET)
	if r==null or int(r.get_meta("width",-1))!=WIDTH or int(r.get_meta("height",-1))!=HEIGHT:return false
	var raw:=Marshalls.base64_to_raw(String(r.get_meta("gzip_float32_le",""))).decompress(WIDTH*HEIGHT*4,FileAccess.COMPRESSION_GZIP)
	if raw.size()!=WIDTH*HEIGHT*4:return false
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(raw)
	source_sha=h.finish().hex_encode()
	if source_sha!=SOURCE_SHA or source_sha!=String(r.get_meta("raw_sha256","")):return false
	values=raw.to_float32_array()
	for v in values:
		if not is_finite(v) or v<=0.:
			values.clear();return false
	if values.size()!=WIDTH*HEIGHT:return false
	_filter_transition_source()
	return true
func source_uv(p:Vector2)->Vector2:
	# Rotation 180 about the exact original native crop pixel center:
	# world X maps north, world Z west. All ring/normal samples remain
	# strictly inside the complete actual crop.
	var q:=p-WORLD_CENTER
	return SOURCE_CENTER_UV-Vector2(q.y/NATIVE_Z_M,q.x/NATIVE_X_M)
func _sample_array(p:Vector2,field:PackedFloat32Array)->float:
	var uv:=source_uv(p)
	if field.is_empty() or uv.x<0. or uv.y<0. or uv.x>WIDTH-1 or uv.y>HEIGHT-1:return NAN
	var a:=Vector2i(uv.floor());var b:=Vector2i(mini(WIDTH-1,a.x+1),mini(HEIGHT-1,a.y+1))
	return lerpf(lerpf(field[a.y*WIDTH+a.x],field[a.y*WIDTH+b.x],uv.x-a.x),lerpf(field[b.y*WIDTH+a.x],field[b.y*WIDTH+b.x],uv.x-a.x),uv.y-a.y)
func sample(p:Vector2)->float:return _sample_array(p,values)
func height(p:Vector2)->float:return OFFSET+GAIN*sample(p)

# Actual native low-pass used exclusively in the artificial transition, not
# to replace or smooth real distal source data. Every rendered source query
# is at least 4 native posts inside the crop, kernel only reaches ±2.
func _filter_transition_source()->void:
	const W=[1.,4.,6.,4.,1.]
	var tmp:=PackedFloat32Array();tmp.resize(values.size());transition_filtered.resize(values.size())
	for y in HEIGHT:
		for x in WIDTH:
			var total:=0.
			for k in range(-2,3):total+=float(W[k+2])*values[y*WIDTH+clampi(x+k,0,WIDTH-1)]
			tmp[y*WIDTH+x]=total/16.
	for y in HEIGHT:
		for x in WIDTH:
			var total:=0.
			for k in range(-2,3):total+=float(W[k+2])*tmp[clampi(y+k,0,HEIGHT-1)*WIDTH+x]
			transition_filtered[y*WIDTH+x]=total/16.
func transition_height(p:Vector2,d:float)->float:
	var raw:=height(p)
	if d>=TRANSITION_M:return raw
	var filtered:=OFFSET+GAIN*_sample_array(p,transition_filtered)
	return lerpf(filtered,raw,smoothstep(600.,TRANSITION_M,d))
