extends RefCounted
## Studio-only genuine-source material variant, independent of cyclorama.
const POSITIVE:="--garage-studio-rubber-source-review"
const NEGATIVE:="--no-garage-studio-rubber-source-review"
const ORIGINAL_PATH="res://shaders/career_tire_preview.gdshader"
const REVIEW_SHADER=preload("res://shaders/career_tire_studio_rubber_source_review.gdshader")
static func requested(args:PackedStringArray)->bool:
	return POSITIVE in args and NEGATIVE not in args
static func effective(args:PackedStringArray,renderer:String,web:bool,physical:bool,source_v2:bool)->bool:
	return requested(args) and renderer=="forward_plus" and not web and physical and source_v2
static func derive(material:ShaderMaterial,args:PackedStringArray,renderer:String,web:bool,physical:bool)->ShaderMaterial:
	if not is_instance_valid(material) or not material.shader or material.shader.resource_path!=ORIGINAL_PATH:return material
	if not effective(args,renderer,web,physical,bool(material.get_shader_parameter("source_art_v2"))):return material
	var review:=ShaderMaterial.new();review.shader=REVIEW_SHADER
	# Exact original names, resources and overrides, including livery and soil.
	# Only the selected Garage material instance receives the derived shader.
	for line in material.shader.code.split("\n"):
		if not line.begins_with("uniform "):continue
		var words:=line.split(" ",false)
		var name:=String(words[2]).split(":")[0].split("=")[0].trim_suffix(";")
		var value:Variant=material.get_shader_parameter(name)
		if value!=null:review.set_shader_parameter(name,value)
	return review
static func apply(material:ShaderMaterial)->ShaderMaterial:
	return derive(material,OS.get_cmdline_user_args(),RenderingServer.get_current_rendering_method(),OS.has_feature("web"),bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)))
