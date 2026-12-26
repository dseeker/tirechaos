extends RefCounted
## Existing credited CC0 scan resources for opt-in native Swiss detail.
## This helper binds material-only inputs; no DEM, mesh, hazard, traction,
## collision normal, tile residency or score state is accessible here.
const BASELINE_SHADER:="res://shaders/swiss_geospatial.gdshader"
const SHADER:="res://shaders/swiss_geospatial_detail.gdshader"
const MAPS:={
	"swiss_weathered_snow_albedo":"res://assets/terrain/snow_03_albedo.jpg",
	"swiss_weathered_snow_normal":"res://assets/terrain/snow_03_normal.jpg",
	"swiss_weathered_snow_roughness":"res://assets/terrain/snow_03_roughness.jpg",
	"swiss_layered_rock_color_height":"res://assets/elevation/dolomite_survey_wall/rock038_color_height.png",
	"swiss_layered_rock_surface":"res://assets/elevation/dolomite_survey_wall/rock038_surface.png"
}
const ROCK_SCAN_MAPS={
	"swiss_layered_rock_color_height":"res://assets/elevation/dolomite_survey_wall/rock045_color_height.png",
	"swiss_layered_rock_surface":"res://assets/elevation/dolomite_survey_wall/rock045_surface.png"
}
## Genuine documented 2.4m surface photogrammetry variant. The same two
## sampler slots are reused; no extra map bound in Web/Compatibility.
static func configure_rock_variant(material:ShaderMaterial,enabled:bool,compatibility:bool)->bool:
	if material==null or material.shader==null or compatibility or OS.has_feature("web") or material.shader.resource_path!=SHADER:return false
	material.set_shader_parameter("swiss_genuine_rock_enabled",false)
	var resources:Dictionary={}
	for parameter in ROCK_SCAN_MAPS:
		var path:String=ROCK_SCAN_MAPS[parameter] if enabled else MAPS[parameter]
		var texture:Texture2D=load(path)
		if texture==null or texture.get_width()!=1024 or texture.get_height()!=1024:return false
		resources[parameter]=texture
	for parameter in resources:material.set_shader_parameter(parameter,resources[parameter])
	material.set_shader_parameter("swiss_genuine_rock_enabled",enabled)
	return enabled

static func select_shader(material:ShaderMaterial,enabled:bool,compatibility:bool)->bool:
	# Dynamic load is deliberate: the normal native shader and its small
	# Web sibling never preload or compile this 16-sampler candidate.
	if material==null or material.shader==null or not enabled or compatibility or OS.has_feature("web") or material.shader.resource_path!=BASELINE_SHADER:return false
	var shader:Shader=load(SHADER)
	if shader==null:return false
	material.shader=shader
	return true

static func configure(material:ShaderMaterial,enabled:bool,compatibility:bool)->bool:
	# Do not even bind the five additional maps to the browser or GL shader.
	# Preserve its earlier sampler count, normal/roughness and output behavior.
	if material==null or material.shader==null or compatibility or OS.has_feature("web") or material.shader.resource_path!=SHADER:return false
	material.set_shader_parameter("swiss_surface_detail_enabled",false)
	if not enabled:return false
	var resources:Dictionary={}
	for parameter in MAPS:
		var texture:Texture2D=load(MAPS[parameter])
		var expected:=2048 if parameter.begins_with("swiss_weathered") else 1024
		if texture==null or texture.get_width()!=expected or texture.get_height()!=expected:return false
		resources[parameter]=texture
	for parameter in resources:material.set_shader_parameter(parameter,resources[parameter])
	material.set_shader_parameter("swiss_surface_detail_enabled",true)
	configure_rock_variant(material,WorldPreviewProfile.enabled("--swiss-genuine-rock"),compatibility)
	return true
