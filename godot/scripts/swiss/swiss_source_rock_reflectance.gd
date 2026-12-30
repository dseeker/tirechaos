extends RefCounted
## Existing credited source rock scan, unchanged geometry and material classification.
## Default-OFF isolated native source-reflectance review. Existing detailed
## shader wins; no added textures/samplers or new resource if baseline is retained.
const STOCK:="res://shaders/swiss_geospatial.gdshader"
const REVIEW:="res://shaders/swiss_geospatial_source_rock_review.gdshader"
const SCAN:={
 "res://assets/terrain/marble_cliff_03_albedo.jpg":"bfd6d3c0ccb10bd9c8d0d6a2383c678a1741603fd28df1bbc710098bebb30a28",
 "res://assets/terrain/marble_cliff_03_normal.jpg":"205321bb1e4c02b5aeed946354f49549d5731b04d6b04c90c88831c9ff20f5a1",
 "res://assets/terrain/marble_cliff_03_roughness.jpg":"bba3c0183f4e63613d5c1de08be8c794b68c1e5a993ae1333292b8cf755f36df"}
static func eligible(requested:bool,renderer:String,web:bool,mobile:bool,compatibility:bool,actual_device:bool,source_shader:String,visual_grade:bool)->bool:
 return requested and renderer=="forward_plus" and not web and not mobile and not compatibility and actual_device and source_shader==STOCK and visual_grade
static func select_shader(material:ShaderMaterial,compatibility:bool)->bool:
 if material==null or material.shader==null:return false
 if not eligible(ExperimentalFeatures.runtime_requested(&"swiss_source_rock_reflectance"),RenderingServer.get_current_rendering_method(),OS.has_feature("web"),OS.has_feature("mobile"),compatibility,RenderingServer.get_rendering_device()!=null,material.shader.resource_path,"--baseline-swiss-visual" not in OS.get_cmdline_user_args()):return false
 # Source texture handles are reused by the original terrain binding loop.
 # Editor source SHA is checked if raw source file exists; native PCK
 # retains the exact imported resource path and dimension, not raw JPEG.
 for path in SCAN:
  if FileAccess.file_exists(path) and FileAccess.get_sha256(path)!=SCAN[path]:return false
  var t:=load(path) as Texture2D
  if t==null or t.resource_path!=path or t.get_size()!=Vector2(2048,2048):return false
 var shader:=load(REVIEW) as Shader
 if shader==null:return false
 material.shader=shader
 return true
