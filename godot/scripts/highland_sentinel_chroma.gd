class_name HighlandSentinelChroma
extends RefCounted
## Relative source chromaticity only. Official measured DTM and existing
## photographic PBR luminance/normal/roughness/coverage remain authoritative.
const FLAG:="--highland-sentinel-macro-color"
const OFF_FLAG:="--no-highland-sentinel-macro-color"
const ROOT:="res://assets/elevation/highland_sentinel_chroma/"
const SOURCE_SHA:="6fad3a442d2e50aeb08f5b04b352d08f13b2f82dff4496b8b58930b482ab8a4c"
const MANIFEST_SHA:="5ccc9fda6460051193857dbb42b8199853b88ff6d589999f2c9f5e87333d2d6d"
const PIXEL_SHA:="583d55f153e45adbce06fcfc483f12ed2b21c557b6c76d6d4da2f7e6859bd610"
const DTM_SHA:="42af5e89998f09d538021396cadc52ff845115ad983128f13aae57e392a0c97c"
const SIZE:=Vector2i(301,300)
var status:="not requested"
var enabled:=false
var map:ImageTexture
var cpu:Image
var bounds:=Vector4.ZERO
var valid_pixels:=0
var confidence_counts:Dictionary={}
static func allowed()->bool:
 var flags:=OS.get_cmdline_user_args()
 return not OS.has_feature("web") and FLAG in flags and not OFF_FLAG in flags
func configure(physical_sha:String)->bool:
 if not allowed():return false
 if physical_sha!=DTM_SHA:status="measured source identity mismatch";return false
 var path:=ROOT+"manifest.json"
 if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=MANIFEST_SHA:status="source chroma manifest missing or changed";return false
 var sources:=ROOT+"SOURCES.json"
 if not FileAccess.file_exists(sources) or FileAccess.get_sha256(sources)!=SOURCE_SHA:status="source chroma provenance missing or changed";return false
 var m:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
 if not m is Dictionary or int(m.schema)!=1 or m.source_dtm_sha256!=DTM_SHA or m.sources_sha256!=SOURCE_SHA or m.pixel_sha256!=PIXEL_SHA or m.image!="chroma_confidence.png" or m.ratio_scale!=1.5:status="invalid source chroma manifest";return false
 if int(m.size_wh[0])!=SIZE.x or int(m.size_wh[1])!=SIZE.y:status="source chroma extent mismatch";return false
 var image_path:=ROOT+"chroma_confidence.png"
 var img:Image
 if ResourceLoader.exists(image_path):
  var imported:=load(image_path) as Texture2D
  if imported!=null:img=imported.get_image()
 if img==null and FileAccess.file_exists(image_path):img=Image.load_from_file(image_path)
 if img==null or img.get_size()!=SIZE:status="invalid source chroma pixels";return false
 if img.is_compressed() and img.decompress()!=OK:status="source chroma compression mismatch";return false
 img.clear_mipmaps();img.convert(Image.FORMAT_RGBA8)
 var data:=img.get_data();var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data)
 if h.finish().hex_encode()!=PIXEL_SHA:status="source chroma pixel checksum mismatch";return false
 for i in range(0,data.size(),4):
  var a:=int(data[i+3]);confidence_counts[a]=int(confidence_counts.get(a,0))+1
  if a==0:
   if data[i]!=0 or data[i+1]!=0 or data[i+2]!=0:status="invalid masked source chroma";return false
  else:valid_pixels+=1
 if valid_pixels!=int(m.valid_land_pixels) or valid_pixels!=81099 or confidence_counts!={0:9201,85:5511,170:5790,255:69798}:status="source chroma confidence counts mismatch";return false
 var b:Array=m.world_pixel_edge_bounds_xz;bounds=Vector4(b[0],b[1],b[2],b[3])
 if absf(bounds.z-bounds.x-SIZE.x*10.)>.001 or absf(bounds.w-bounds.y-SIZE.y*10.)>.001:status="metric source grid mismatch";return false
 cpu=img.duplicate();img.generate_mipmaps();map=ImageTexture.create_from_image(img)
 if map==null:status="source chroma texture creation failed";return false
 enabled=true;status="verified multi-date source RGB chromaticity with neutral invalid fallback"
 return true
func apply(material:ShaderMaterial)->void:
 if not enabled:return
 material.set_shader_parameter("sentinel_chroma_map",map)
 material.set_shader_parameter("sentinel_chroma_bounds",bounds)
 material.set_shader_parameter("sentinel_chroma_enabled",true)
func sample_value(p:Vector2)->Color:
 # Exact nearest CPU source witness for tests; actual shader uses
 # confidence-premultiplied linear/mip filtering within these same edges.
 if not enabled or cpu==null:return Color(0,0,0,0)
 var u:=(p-Vector2(bounds.x,bounds.y))/Vector2(bounds.z-bounds.x,bounds.w-bounds.y)
 if u.x<0. or u.y<0. or u.x>=1. or u.y>=1.:return Color(0,0,0,0)
 return cpu.get_pixelv(Vector2i(floori(u.x*SIZE.x),floori(u.y*SIZE.y)))
func snapshot()->Dictionary:
 return {"enabled":enabled,"status":status,"manifest_sha256":MANIFEST_SHA,"pixel_sha256":PIXEL_SHA,"bounds":str(bounds),"valid_pixels":valid_pixels,"confidence_counts":confidence_counts,"rgb_native_m":10,"scl_native_m":20,"relative_chroma_only":true,"original_pbr_luminance_authority":true,"geometry_physics_unchanged":true}
