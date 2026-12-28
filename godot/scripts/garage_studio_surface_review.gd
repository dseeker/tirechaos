extends RefCounted
## Studio-only real-source comparison, no gameplay or original thumbnail shader.
const POSITIVE:="--garage-studio-surface-review"
const NEGATIVE:="--no-garage-studio-surface-review"
const SURFACE_SHADER=preload("res://shaders/career_tire_studio_surface_review.gdshader")
static func requested(args:PackedStringArray)->bool:
	return POSITIVE in args and not NEGATIVE in args
static func effective(args:PackedStringArray,renderer:String,web:bool,source_v2:bool)->bool:
	return requested(args) and renderer=="forward_plus" and not web and source_v2
static func apply(material:ShaderMaterial)->ShaderMaterial:
	var source_v2:bool=bool(material.get_shader_parameter("source_art_v2"))
	if not effective(OS.get_cmdline_user_args(),RenderingServer.get_current_rendering_method(),OS.has_feature("web"),source_v2):return material
	var review:=ShaderMaterial.new()
	review.shader=SURFACE_SHADER
	# The derived shader preserves every original uniform name and default.
	# Explicit resource/scalar/vector overrides are copied from the supplied
	# selected tire and its independently applied livery, never recomputed.
	for line in material.shader.code.split("\n"):
		if not line.begins_with("uniform "):continue
		var words:=line.split(" ",false)
		var name:=String(words[2]).split(":")[0].split("=")[0].trim_suffix(";")
		var value:Variant=material.get_shader_parameter(name)
		if value!=null:review.set_shader_parameter(name,value)
	return review
