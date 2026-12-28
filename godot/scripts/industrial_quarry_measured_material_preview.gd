extends RefCounted
## Development-only bounded measured exterior material. Default/negative,
## missing/corrupt, Web and invalid resource paths retain the exact old material.
const FEATURE:="--review-quarry-measured-material"
const NEGATIVE:="--no-review-quarry-measured-material"
const DIR:="--quarry-material-source-pack="
const BASE:="res://shaders/industrial_course_ground.gdshader"
const CANDIDATE:="res://shaders/industrial_quarry_measured_material.gdshader"
const RULES_SHA:="b45306129b2170ff4c867b6ee4214a28851c8524b1b1d0a544d328f96a38f896"
const CHROMA_SHA:="03c6ac52879bcf9393cbf8a9dcf559fd33adb4c3d55af5b55878fcc6bdf4f561"
const BASE_PARAMETERS:PackedStringArray=["gravel_color","gravel_normal","gravel_rough","concrete_color","concrete_normal","concrete_arm","concrete_scale_m","gravel_scale_m","reference_weathering"]
const MAPS:={
	"measured_rock_color":["res://assets/terrain/rock_ground_02_albedo.jpg",2048,"c8d35e03a2d2b2dfb39d686e44e45b9ceff3bdc5e9ed9e82393997b1d2a48880"],
	"measured_rock_normal":["res://assets/terrain/rock_ground_02_normal.jpg",2048,"661b107c1abcd82c7447f8c49238b504f02e8d12aa0406c029410f8073f12ba5"],
	"measured_rock_rough":["res://assets/terrain/rock_ground_02_roughness.jpg",2048,"c664d5b3f0050609fb8e0947853abad250dced99a15cd27beb15e074d102912f"],
	"measured_grass_color":["res://assets/terrain/leafy_grass_albedo.jpg",2048,"8e1c6d21365d4b89bc5a35ab664da98a78dbc3ab9ba6100474881c8619a5b113"],
	"measured_grass_normal":["res://assets/terrain/leafy_grass_normal.jpg",2048,"df0cf0ce96e653f033e5b934d5b12995464bda027aa53bd12e329be889aa9f45"],
	"measured_grass_rough":["res://assets/terrain/leafy_grass_roughness.jpg",2048,"34e1733bf4064b6950a575ff57e78c8b7ff71b63749eb48a49221bd65de6fb4f"],
	"measured_cliff_color":["res://assets/elevation/dolomite_survey_wall/rock045_color_height.png",1024,"5856be47cf5591ff3ebe71d35b91cf782e38b035a0b3a2b2084dbb6e20fdb9eb"],
	"measured_cliff_surface":["res://assets/elevation/dolomite_survey_wall/rock045_surface.png",1024,"527f38324b97c31aff9c32a1aae89e1eced05448af42d04fae6ad1b2802968ef"]
}
static func select(base:Material)->Material:
	var args:=OS.get_cmdline_user_args()
	if not FEATURE in args or NEGATIVE in args or OS.has_feature("web") or WebProfile.compatibility():return base
	if not base is ShaderMaterial:return base
	var original:=base as ShaderMaterial
	if original.shader==null or original.shader.resource_path!=BASE:return base
	var folder:="";var seen:=false
	for arg in args:
		if arg.begins_with(DIR):
			if seen:return base
			seen=true;folder=arg.substr(DIR.length())
	if folder.is_empty():return base
	var rp:=folder.path_join("quarry-material-source-rules.png");var cp:=folder.path_join("quarry-material-source-chroma.png")
	if FileAccess.get_sha256(rp)!=RULES_SHA or FileAccess.get_sha256(cp)!=CHROMA_SHA:return base
	var rules:=Image.new();var chroma:=Image.new()
	if rules.load(rp)!=OK or chroma.load(cp)!=OK:return base
	if rules.get_size()!=Vector2i(400,400) or chroma.get_size()!=Vector2i(400,400) or rules.get_format()!=Image.FORMAT_RGBA8 or chroma.get_format()!=Image.FORMAT_RGBA8:return base
	# Byte-level source class qualification, no dark or other source chroma.
	var rd:=rules.get_data();var cd:=chroma.get_data();var eligible:=0;var green:=0;var steep:=0;var qualified:=0
	for i in 160000:
		var k:=i*4;var hard:=rd[k];var g:=rd[k+1];var s:=rd[k+2];var alpha:=rd[k+3];var chroma_a:=cd[k+3]
		if hard!=0 and hard!=255:return base
		if hard==0:
			if g!=0 or s!=0 or alpha!=0 or chroma_a!=0:return base
		else:
			eligible+=1
			if g==255:green+=1
			elif g!=0:return base
			if s==255:steep+=1
			elif s!=0:return base
			if g==255 and s==255:return base
			if chroma_a>0:
				if g==0 and s==0:return base
				qualified+=1
	if eligible!=121160 or green!=62840 or steep!=4005 or qualified!=66845:return base
	if rules.generate_mipmaps()!=OK or chroma.generate_mipmaps()!=OK:return base
	var texture_maps:Dictionary={}
	for name in MAPS:
		var item:Array=MAPS[name]
		if FileAccess.get_sha256(item[0])!=item[2]:return base
		var tex:Texture2D=load(item[0])
		if tex==null or tex.get_width()!=item[1] or tex.get_height()!=item[1]:return base
		texture_maps[name]=tex
	var shader:Shader=load(CANDIDATE)
	if shader==null:return base
	var material:=ShaderMaterial.new();material.shader=shader
	for name in BASE_PARAMETERS:material.set_shader_parameter(name,original.get_shader_parameter(name))
	for name in texture_maps:material.set_shader_parameter(name,texture_maps[name])
	material.set_shader_parameter("measured_rules",ImageTexture.create_from_image(rules));material.set_shader_parameter("measured_chroma",ImageTexture.create_from_image(chroma));return material
