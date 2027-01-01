class_name IrishTurfRelief
extends RefCounted
## Existing exact CC0 turf sources: original provider displacement maps
## aligned to current albedo/GL normal/ORM UVs. Visual native branch only.
const ID=&"irish_turf_relief_review"
const SHADER="res://shaders/irish_field_wetbed_relief.gdshader"
const SHORT="res://assets/irish_turf_relief/grass005_height.jpg"
const DENSE="res://assets/irish_turf_relief/grass001_height.jpg"
const SHORT_SIZE:=Vector2i(1024,1024)
const DENSE_SIZE:=Vector2i(2048,2048)
const SHORT_DEPTH_M:=.025
const DENSE_DEPTH_M:=.035
static func source_ok(path:String,size:Vector2i)->bool:
	if not ResourceLoader.exists(path):return false
	var t:=load(path) as Texture2D
	return t!=null and Vector2i(t.get_width(),t.get_height())==size
static func enabled()->bool:
	return ExperimentalFeatures.runtime_requested(ID) and ExperimentalFeatures.unavailable_reason(ID).is_empty() and ResourceLoader.exists(SHADER) and source_ok(SHORT,SHORT_SIZE) and source_ok(DENSE,DENSE_SIZE)
static func bind(mat:ShaderMaterial)->void:
	mat.set_shader_parameter("irish_turf_relief_enabled",true)
	mat.set_shader_parameter("irish_short_height",load(SHORT))
	mat.set_shader_parameter("irish_dense_height",load(DENSE))
	mat.set_shader_parameter("irish_short_depth_m",SHORT_DEPTH_M)
	mat.set_shader_parameter("irish_dense_depth_m",DENSE_DEPTH_M)
