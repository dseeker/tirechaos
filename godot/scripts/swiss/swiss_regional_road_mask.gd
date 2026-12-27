class_name SwissRegionalRoadMask
extends RefCounted
## Verified actual official road-role coverage, single immutable CPU RG mask
## for exact terrain face grouping and same GPU material source. No network.
const DIRECTORY:="res://assets/elevation/swiss/source_coverage/road"
const MANIFEST_SHA:="5c4877ea24928fdcbc72a2ecaba826a2dd4aa4d43a98659724803060b24e0ab9"
const MASK_SHA:="601c69c5380ed65678813d3d18d2588dc699226ef27fea053232f5fa9445ae49"
const DECODED_SHA:="eac834b7920f67546deeb542fc71d28eb06d4604733625feec9c073a277894b8"
const MIN:=Vector2(3360.,320.)
const MAX:=Vector2(4480.,1440.)
const WIDTH:=2240
const GPU_LIMIT:=125829120
const PBR={
 "regional_hard_albedo":{"file":"asphalt_02_diff.jpg","sha":"28f5ba8690553f192c0e5e1a5ff40f34765b4b93f4cc7059b1a3e9c795b6c28c"},
 "regional_hard_normal":{"file":"asphalt_02_nor_gl.jpg","sha":"ffe49db71a0fd34c1e259625df66a302a237597d6ef655307987ec4e45bc6f21"},
 "regional_hard_roughness":{"file":"asphalt_02_rough.jpg","sha":"b9a516b61b7040a9245ac206642d5f767ad9589a0169c4a1668221429e8a998c"},
 "regional_natural_albedo":{"file":"gravel_floor_02_diff.jpg","sha":"27c8953655dd2f289106106bb2c2c4845f77152bf1621b3d7091bd43b5083ffc"},
 "regional_natural_normal":{"file":"gravel_floor_02_nor_gl.jpg","sha":"90f2f22016142f5ad725f8fc5540d8c9ad347db233b7540e2ab33f25ba9298e4"},
 "regional_natural_roughness":{"file":"gravel_floor_02_rough.jpg","sha":"76f84ef27c72cffb1b1906c6a5b06cb06db664d2d6cb6c0ba2ee996c04e2607d"}
}
var roles:=PackedByteArray()
var gpu_bytes:=0
var loaded:=false
var bound_material:ShaderMaterial
static func kind_at(bytes:PackedByteArray,q:Vector2)->String:
 if bytes.is_empty() or q.x<MIN.x or q.y<MIN.y or q.x>=MAX.x or q.y>=MAX.y:return ""
 var p:=Vector2i(floori((q.x-MIN.x)*2.),floori((q.y-MIN.y)*2.))
 var i:=(p.y*WIDTH+p.x)*2
 if i+1>=bytes.size():return ""
 if bytes[i]>=128:return "ROAD_HARD"
 if bytes[i+1]>=128:return "ROAD_NATURAL"
 return ""
static func friction(kind:String)->float:
 return .82 if kind=="ROAD_HARD" else .60 if kind=="ROAD_NATURAL" else 0.
func configure(mat:ShaderMaterial)->bool:
 if OS.has_feature("web") or mat==null:return false
 var manifest:=DIRECTORY.path_join("swiss_regional_road_manifest.json")
 var mask:=DIRECTORY.path_join("swiss_regional_road_roles_50cm.png")
 if FileAccess.get_sha256(manifest)!=MANIFEST_SHA or FileAccess.get_sha256(mask)!=MASK_SHA:return false
 var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(manifest))
 if not data is Dictionary or data.world_bbox!=[3360.,320.,4480.,1440.] or int(data.exact_whole_and_tiled_feature_count)!=64:return false
 var img:=Image.load_from_file(mask)
 if img==null or img.get_size()!=Vector2i(WIDTH,WIDTH):return false
 img.convert(Image.FORMAT_RG8);roles=img.get_data()
 var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256);ctx.update(roles)
 if ctx.finish().hex_encode()!=DECODED_SHA:return false
 # Verify actual source texture pack even in headless; no visual acceptance
 # is claimed without native texture allocation and real screenshot.
 for key in PBR:
  var row:Dictionary=PBR[key]
  if FileAccess.get_sha256(DIRECTORY.path_join(row.file))!=row.sha:return false
 if DisplayServer.get_name()!="headless":
  bound_material=mat
  if not mat.shader.resource_path in ["res://shaders/swiss_geospatial_regional_photo.gdshader","res://shaders/swiss_geospatial_detail_regional_photo.gdshader"]:return false
  if img.generate_mipmaps()!=OK:return false
  gpu_bytes=img.get_data().size()
  var tex:=ImageTexture.create_from_image(img)
  if tex==null:return false
  mat.set_shader_parameter("regional_road_roles",tex)
  for key in PBR:
   var row:Dictionary=PBR[key]
   var texture_image:=Image.load_from_file(DIRECTORY.path_join(row.file))
   if texture_image==null or texture_image.get_size()!=Vector2i(2048,2048):return false
   texture_image.convert(Image.FORMAT_L8 if str(key).ends_with("roughness") else Image.FORMAT_RGB8)
   if texture_image.generate_mipmaps(str(key).ends_with("normal"))!=OK:return false
   gpu_bytes+=texture_image.get_data().size()
   var resource:=ImageTexture.create_from_image(texture_image)
   if resource==null:return false
   mat.set_shader_parameter(key,resource)
  if gpu_bytes>GPU_LIMIT:return false
  mat.set_shader_parameter("regional_road_enabled",true)
 loaded=true
 return true

func shutdown()->void:
 # Explicitly release dynamic GPU textures from the live ShaderMaterial
 # before region/scene teardown; never leak source pack GPU resources.
 if is_instance_valid(bound_material):
  bound_material.set_shader_parameter("regional_road_enabled",false)
  bound_material.set_shader_parameter("regional_road_roles",null)
  for key in PBR:bound_material.set_shader_parameter(key,null)
 bound_material=null
 roles.clear()
 loaded=false
