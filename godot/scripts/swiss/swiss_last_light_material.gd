extends RefCounted
## New independent geographic art material, not a patch to prior palette.
const SOURCE:="res://assets/swiss_last_light/survey/"
const ROOT:="res://assets/terrain/"
const WHOLE:="res://assets/elevation/swiss/photo/swiss_photo_macro_2048.jpg"
const TILE:=SOURCE+"swissimage_tile_50cm.jpg"
const CROP:=SOURCE+"swissimage_native_10cm.jpg"
const MANIFEST:=SOURCE+"swiss_last_light_survey.json"
const PHOTO_RAW_SHA:="ba3aa0a209c2a137123bcf55a548c0359cdd771acdff16a40b889566e75a3a03"
const DTM_RAW_SHA:="968eaac42a8d909cd73ee4a35d5b0883e6889c677fc7a6621c65f4ea95948068"

static func _verified_photo_inputs()->bool:
	if not FileAccess.file_exists(MANIFEST):return false
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not parsed is Dictionary:return false
	var m:Dictionary=parsed
	var sources:Array=m.get("sources",[])
	if sources.size()!=2 or str(sources[0].get("sha256",""))!=PHOTO_RAW_SHA or str(sources[1].get("sha256",""))!=DTM_RAW_SHA:return false
	if str(sources[0].get("item_id",""))!="swissimage-dop10_2022_2784-1189" or str(sources[1].get("item_id",""))!="swissalti3d_2023_2784-1189":return false
	if m.get("photo_world_bounds",[])!=[3040.,720.,4040.,1720.] or not is_equal_approx(float(m.get("photo_native_gsd_m",0.)),.1):return false
	var crop:Dictionary=m.get("photo_native_crop",{})
	if int(crop.get("x0",-1))!=0 or int(crop.get("y0",-1))!=1600 or int(crop.get("w",-1))!=2560 or int(crop.get("h",-1))!=2560:return false
	var outputs:Dictionary=m.get("outputs",{})
	for path in [TILE,CROP]:
		var expected:Dictionary=outputs.get(path.get_file(),{})
		var digest:String=str(expected.get("sha256",""))
		if digest.length()!=64:return false
		# Build/source render: exact generated file digest matches manifest.
		# JPEG bits can legitimately vary with encoder; original source bytes,
		# native dimensions, crop and registration above cannot vary.
		if FileAccess.file_exists(path) and FileAccess.get_sha256(path)!=digest:return false
		if not OS.has_feature("template") and not FileAccess.file_exists(path):return false
	return true

static func create()->ShaderMaterial:
	if WebProfile.compatibility():return null
	if not ResourceLoader.exists(TILE) or not ResourceLoader.exists(CROP) or not ResourceLoader.exists(WHOLE):return null
	if not _verified_photo_inputs():return null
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
