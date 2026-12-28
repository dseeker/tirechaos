extends RefCounted
## Independent native-only dated class material. Does not read RGB brightness,
## change geometry/collision, camera, environment, ice/snow physics or scoring.
const FEATURE:="--review-everest-dated-snow-class"
const NEGATIVE:="--no-review-everest-dated-snow-class"
const DIR:="--everest-dated-snow-pack="
const BASE:="res://shaders/everest_geospatial.gdshader"
const CANDIDATE:="res://shaders/everest_geospatial_dated_snow.gdshader"
const MASK_SHA:="8a3df0453da3e1558938ea280d5874299943f694208ed0b3c3bde4343308fc95"
const SNOW02_SHA:="d185c2853c7e674161789db4eed1c5708d85e4f6e3dcb5698209568adf02aa98"
const SNOW03_SHA:="5ea976f2bcfaebff4b725e4ca1fc02d4ffd9f5c2f972cb7ff10473991bf390f7"
const PARAMETERS:PackedStringArray=["snow_albedo","snow_normal","snow_roughness","rock_albedo","rock_normal","rock_roughness","snow_patch_albedo","scree_albedo","ice_albedo","ice_roughness","snow_renderer_gain","rock_renderer_gain","survey_relief_visual","survey_relief_map","survey_sun_occlusion","survey_shadow_end_m"]
static func select(base:ShaderMaterial,source_relief:bool)->ShaderMaterial:
	var args:=OS.get_cmdline_user_args()
	if base==null or not source_relief or not FEATURE in args or NEGATIVE in args or OS.has_feature("web") or WebProfile.compatibility():return base
	if base.shader==null or base.shader.resource_path!=BASE:return base
	var folder:="";var seen:=false
	for arg in args:
		if arg.begins_with(DIR):
			if seen:return base
			seen=true;folder=arg.substr(DIR.length())
	if folder.is_empty():return base
	var path:=folder.path_join("everest-april2024-qualified-snow-class-prior.png")
	if FileAccess.get_sha256(path)!=MASK_SHA or FileAccess.get_sha256("res://assets/terrain/snow_02_albedo.jpg")!=SNOW02_SHA or FileAccess.get_sha256("res://assets/terrain/snow_03_albedo.jpg")!=SNOW03_SHA:return base
	var image:=Image.new()
	if image.load(path)!=OK or image.get_size()!=Vector2i(769,769) or image.get_format()!=Image.FORMAT_RGBA8:return base
	# All data is class/coverage only. Exact both-date/single-date separation,
	# no conflict/invalid sample confidence, no RGB brightness source.
	var bytes:=image.get_data();var count:=0;var both:=0;var single:=0
	for i in 591361:
		var k:=i*4;var hard:=bytes[k];var agreement:=bytes[k+1];var one_date:=bytes[k+2];var confidence:=bytes[k+3]
		if hard==0:
			if agreement!=0 or one_date!=0 or confidence!=0:return base
		elif hard==255:
			count+=1
			if agreement==255 and one_date==0:both+=1
			elif agreement==0 and one_date==255:
				if confidence>166:return base
				single+=1
			else:return base
		else:return base
	if count!=255142 or both!=214069 or single!=41073 or image.generate_mipmaps()!=OK:return base
	var shader:Shader=load(CANDIDATE)
	if shader==null:return base
	var material:=ShaderMaterial.new();material.shader=shader
	for name in PARAMETERS:
		var value:Variant=base.get_shader_parameter(name)
		# Native terrain gains are shader defaults unless deliberately set.
		if value!=null:material.set_shader_parameter(name,value)
	material.set_shader_parameter("dated_snow_class_prior",ImageTexture.create_from_image(image));return material
