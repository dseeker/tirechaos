class_name IrishDingleApron
extends RefCounted
## Visual-only continuous inland Dingle GLO30 DSM, not the playable survey.
## Native source 151 x 157 posts, 28.50 x 30.91 m at this latitude.
## Horizontal local ENU 1:1, restrained vertical adaptation for a fictional
## first meadow. No repeating ridges, no NoData, no physics modification.
const ASSET:="res://assets/elevation/irish_dingle_apron/dingle_apron.tres"
const WIDTH:=151
const HEIGHT:=157
const SOURCE_SHA:="fa4d80fd0acdd8b0db75038909ac3d88e01b69aa3133bf3cbdaf1489aeee3ffa"
const FIRST_LON:=-10.32625
const FIRST_LAT:=52.196666666666665
const CENTER_LAT:=52.175
const CENTER_LON:=-10.295
const METRES_LAT:=111270.6758715427
const METRES_LON:=68409.89003473327
const NATIVE_LON_STEP:=1./2400.
const NATIVE_LAT_STEP:=1./3600.
const WORLD_CENTER:=Vector2(560.,0.)
const GAIN:=.55
const OFFSET:=8.
const TRANSITION:=720.
const SPACING:=32.
var values:=PackedFloat32Array()
var source_sha:=""
static func allowed()->bool:
	return ExperimentalFeatures.runtime_requested(&"irish_dingle_skyline") and ExperimentalFeatures.unavailable_reason(&"irish_dingle_skyline").is_empty()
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
	return values.size()==WIDTH*HEIGHT
func source_uv(p:Vector2)->Vector2:
	# Pixel-center georeferencing from original tile. X increases south,
	# Z east; all visual apron bounds strictly inside the complete crop.
	var dx:float=p.x-WORLD_CENTER.x;var dz:float=p.y-WORLD_CENTER.y
	var lat:float=CENTER_LAT-dx/METRES_LAT;var lon:float=CENTER_LON+dz/METRES_LON
	return Vector2((lon-FIRST_LON)/NATIVE_LON_STEP,(FIRST_LAT-lat)/NATIVE_LAT_STEP)
func sample(p:Vector2)->float:
	var uv:=source_uv(p)
	if values.is_empty() or uv.x<0. or uv.y<0. or uv.x>WIDTH-1 or uv.y>HEIGHT-1:return NAN
	var a:=Vector2i(uv.floor());var b:=Vector2i(mini(WIDTH-1,a.x+1),mini(HEIGHT-1,a.y+1))
	return lerpf(lerpf(values[a.y*WIDTH+a.x],values[a.y*WIDTH+b.x],uv.x-a.x),lerpf(values[b.y*WIDTH+a.x],values[b.y*WIDTH+b.x],uv.x-a.x),uv.y-a.y)
func height(p:Vector2)->float:return OFFSET+GAIN*sample(p)
