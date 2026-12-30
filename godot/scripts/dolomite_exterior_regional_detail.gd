extends RefCounted
## Exact official CC0 South Tyrol native 2.5m source exterior relief,
## numeric orthometric elevations unchanged; no physical/playable change.
const PATH:="res://assets/elevation/dolomite_exterior_regional_detail/"
const MANIFEST:=PATH+"manifest.json"
const MANIFEST_SHA:="ee4a5e4a6e13b4e55f9f394cd15263c06bb239827eeba313ecf735e3609cb874"
const STEP:=2.5
const WIDTH:=256
const RAW_BYTES:=262144
const OLD_STEP:=40.0
const EDGE_STRIP:=40.0
const FADE:=80.0
const EXPECTED:={"full_weight":[3800.,5160.,4400.,5760.],"positive_contrast":[3840.,4520.,4440.,5120.],"negative_contrast":[5080.,2240.,5680.,2840.]}
var patches:Array[Dictionary]=[]
static func requested()->bool:return ExperimentalFeatures.runtime_requested(&"dolomite_exterior_regional_detail")
static func policy(wanted:bool,renderer:String,web:bool,mobile:bool,device:bool,geographic:bool,datum:float)->bool:
 return wanted and renderer=="forward_plus" and not web and not mobile and device and geographic and datum==900.0
static func digest(data:PackedByteArray)->String:
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
func configure(datum:float)->bool:
 patches.clear()
 if not policy(requested(),RenderingServer.get_current_rendering_method(),OS.has_feature("web"),OS.has_feature("mobile"),RenderingServer.get_rendering_device()!=null,WorldPreviewProfile.dolomite_geographic_active() and WorldPreviewProfile.enabled("--dolomite-survey-geographic-horizon"),datum):return false
 return decode_source()
func decode_source()->bool:
 patches.clear()
 if not FileAccess.file_exists(MANIFEST) or FileAccess.get_sha256(MANIFEST)!=MANIFEST_SHA:return false
 var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
 if not manifest is Dictionary or manifest.get("patches",[]).size()!=3 or float(manifest.get("datum_offset_m",0))!=900.:return false
 var decoded:Array[Dictionary]=[]
 var names:Dictionary={}
 for row in manifest.patches:
  var label:String=row.name
  if not EXPECTED.has(label) or names.has(label) or row.aligned_visual_patch_bounds_xz!=EXPECTED[label] or row.dimensions.size()!=2 or int(row.dimensions[0])!=WIDTH or int(row.dimensions[1])!=WIDTH or float(row.spacing_m)!=STEP or int(row.valid_pixels)!=65536 or int(row.raw_float32_bytes)!=RAW_BYTES:return false
  var file:=PATH+String(row.packed_file)
  if not FileAccess.file_exists(file) or FileAccess.get_sha256(file)!=row.packed_sha256:return false
  var packed:=FileAccess.get_file_as_bytes(file)
  if packed.size()!=int(row.packed_bytes):return false
  var raw:=packed.decompress(RAW_BYTES,FileAccess.COMPRESSION_DEFLATE)
  if raw.size()!=RAW_BYTES or digest(raw)!=row.raw_sha256:return false
  var values:=raw.to_float32_array()
  if values.size()!=WIDTH*WIDTH:return false
  for h in values:
   if not is_finite(h) or h<0.0 or h>4000.0:return false
  var origin:=Vector2(float(row.source_world_center_origin_xz[0]),float(row.source_world_center_origin_xz[1]))
  var limits:Array=row.aligned_visual_patch_bounds_xz;var rect:=Rect2(Vector2(float(limits[0]),float(limits[1])),Vector2(float(limits[2])-float(limits[0]),float(limits[3])-float(limits[1])))
  if rect.size!=Vector2(600.,600.) or rect.position.x<origin.x or rect.position.y<origin.y or rect.end.x>origin.x+255.*STEP or rect.end.y>origin.y+255.*STEP:return false
  if rect.position.x>=0.0 and rect.position.y>=0.0 and maxf(rect.position.x,rect.position.y)<4200.0:return false
  if maxf(rect.end.x,rect.end.y)>6400.0:return false
  for prior in decoded:
   if rect.intersects(prior.rect,true):return false
  names[label]=true
  decoded.append({"name":label,"origin":origin,"rect":rect,"height_values":values,"raw_sha":row.raw_sha256})
 if decoded.size()!=3:return false
 patches=decoded
 return true
func covers_cell(lo:Vector2,hi:Vector2)->bool:
 for q in patches:
  var rect:Rect2=q.rect
  if lo.x>=rect.position.x and lo.y>=rect.position.y and hi.x<=rect.end.x and hi.y<=rect.end.y:return true
 return false
static func edge_distance(p:Vector2,rect:Rect2)->float:
 return minf(minf(p.x-rect.position.x,rect.end.x-p.x),minf(p.y-rect.position.y,rect.end.y-p.y))
static func source_absolute(p:Vector2,q:Dictionary)->float:
 var origin:Vector2=q.origin;var values:PackedFloat32Array=q.height_values
 var u:=clampf((p.x-origin.x)/STEP,0.0,255.0);var v:=clampf((p.y-origin.y)/STEP,0.0,255.0)
 var x:=mini(floori(u),254);var z:=mini(floori(v),254);var fx:=u-x;var fz:=v-z;var i:=z*WIDTH+x
 # Match the actual emitted detailed grid diagonal. At exact native posts
 # retain the exact original float source sample, not a resampled height.
 var a:float=values[i];var b:float=values[i+1];var c:float=values[i+WIDTH];var d:float=values[i+WIDTH+1]
 return a+(b-a)*fx+(c-a)*fz if fx+fz<=1. else d+(c-d)*(1.-fx)+(b-d)*(1.-fz)
static func native_axis(lo:float,hi:float,origin:float)->PackedFloat32Array:
 var out:=PackedFloat32Array([lo])
 for i in WIDTH:
  var p:=origin+i*STEP
  if p>lo and p<hi:out.append(p)
 out.append(hi);return out
