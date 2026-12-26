extends RefCounted
## New independent geographic art material, not a patch to prior palette.
const SOURCE:="res://assets/swiss_last_light/survey/"
const ROOT:="res://assets/terrain/"
const WHOLE:="res://assets/elevation/swiss/photo/swiss_photo_macro_2048.jpg"
const TILE:=SOURCE+"swissimage_tile_50cm.jpg"
const CROP:=SOURCE+"swissimage_native_10cm.jpg"
const TILE_SHA:="f07e926e3579cf5665b9d45e614d2c794984d7d9e8f849278e080807f84eabec"
const CROP_SHA:="ace382bf0a67bc0c16092c91c4d721d7ef1d95dbcad4f936f8eaa7a10b7dd2e3"

static func create()->ShaderMaterial:
	if WebProfile.compatibility():return null
	if not ResourceLoader.exists(TILE) or not ResourceLoader.exists(CROP) or not ResourceLoader.exists(WHOLE):return null
	# Source file SHA is checked in editor/review and builds. Exported images
	# resolve through compressed ResourceLoader remap; do not expect source JPG.
	if not OS.has_feature("template"):
		if FileAccess.get_sha256(TILE)!=TILE_SHA or FileAccess.get_sha256(CROP)!=CROP_SHA:return null
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/swiss_last_light_terrain.gdshader")
	var tile:Texture2D=load(TILE);var crop:Texture2D=load(CROP)
	if tile.get_width()!=2000 or crop.get_width()!=2560:return null
	mat.set_shader_parameter("whole_photo",load(WHOLE))
	mat.set_shader_parameter("tile_photo",tile)
	mat.set_shader_parameter("crop_photo",crop)
	for role in ["grass","soil","rock","snow"]:
		var id:String={"grass":"short_grass","soil":"rock_ground_02","rock":"marble_cliff_03","snow":"snow_02"}[role]
		for channel in ["albedo","normal","roughness"]:
			var tex:Texture2D=load(ROOT+id+"_"+channel+".jpg")
			if tex==null:return null
			mat.set_shader_parameter(role+"_"+("color" if channel=="albedo" else channel),tex)
	var ground:="res://assets/swiss_last_light/forrest_ground_03/"
	if ResourceLoader.exists(ground+"albedo.jpg") and ResourceLoader.exists(ground+"normal.jpg") and ResourceLoader.exists(ground+"arm.jpg"):
		mat.set_shader_parameter("soil_color",load(ground+"albedo.jpg"))
		mat.set_shader_parameter("soil_normal",load(ground+"normal.jpg"))
		mat.set_shader_parameter("soil_roughness",load(ground+"arm.jpg"))
		mat.set_shader_parameter("soil_roughness_is_arm",true)
		mat.set_shader_parameter("soil_span_m",2.0)
	var rock:="res://assets/swiss_last_light/rock_face_02/textures/"
	if ResourceLoader.exists(rock+"rock_face_02_diff_2k.jpg") and ResourceLoader.exists(rock+"rock_face_02_nor_gl_2k.jpg") and ResourceLoader.exists(rock+"rock_face_02_arm_2k.jpg"):
		mat.set_shader_parameter("rock_color",load(rock+"rock_face_02_diff_2k.jpg"))
		mat.set_shader_parameter("rock_normal",load(rock+"rock_face_02_nor_gl_2k.jpg"))
		mat.set_shader_parameter("rock_roughness",load(rock+"rock_face_02_arm_2k.jpg"))
		mat.set_shader_parameter("rock_roughness_is_arm",true)
	return mat
