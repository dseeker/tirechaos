extends RefCounted
const ROAD=preload("res://scripts/swiss/swiss_last_light_road_layout.gd")
const SOURCE:="res://assets/swiss_last_light/"
const TERRAIN:="res://assets/terrain/"
const GROUND:="res://assets/swiss_last_light_ground/"
const GROUND_FLAG:="--swiss-last-light-ground-cover"
static func upgraded()->bool:return ROAD.art() and GROUND_FLAG in OS.get_cmdline_user_args()
static func create(layout:Dictionary)->ShaderMaterial:
	if not ROAD.art() or layout.is_empty() or not ROAD.mask_verified():return null
	var paths:Dictionary={
		"source_road_mask":ROAD.MASK,
		"whole_photo":"res://assets/elevation/swiss/photo/swiss_photo_macro_2048.jpg",
		"gravel_color":SOURCE+"gravel_road/albedo.jpg","gravel_normal":SOURCE+"gravel_road/normal.jpg","gravel_arm":SOURCE+"gravel_road/arm.jpg",
		"forest_color":SOURCE+"forrest_ground_03/albedo.jpg","forest_normal":SOURCE+"forrest_ground_03/normal.jpg","forest_arm":SOURCE+"forrest_ground_03/arm.jpg",
		"grass_color":TERRAIN+"short_grass_albedo.jpg","grass_normal":TERRAIN+"short_grass_normal.jpg","grass_roughness":TERRAIN+"short_grass_roughness.jpg",
		"rock_color":SOURCE+"rock_face_02/textures/rock_face_02_diff_2k.jpg","rock_normal":SOURCE+"rock_face_02/textures/rock_face_02_nor_gl_2k.jpg",
		"snow_color":TERRAIN+"snow_02_albedo.jpg","snow_normal":TERRAIN+"snow_02_normal.jpg"
	}
	var material:=ShaderMaterial.new();material.shader=load("res://shaders/swiss_last_light_road_ground_pbr.gdshader") if upgraded() else preload("res://shaders/swiss_last_light_road_terrain.gdshader")
	for parameter in paths:
		if not ResourceLoader.exists(paths[parameter]):return null
		var resource:=load(paths[parameter]) as Texture2D
		if resource==null:return null
		material.set_shader_parameter(parameter,resource)
	if upgraded():
		# Every role uses the same original 2m provider footprint and actual
		# 4K diffuse/GL normal/ARM/height. No synthesized surface or elevation.
		for role in ["gravel","forest","grass"]:
			var id:String={"gravel":"gravel_road","forest":"forrest_ground_03","grass":"leafy_grass"}[role]
			for channel in ["color","normal","arm","height"]:
				var file:String={"color":"diff.jpg","normal":"nor_gl.jpg","arm":"arm.jpg","height":"disp.png"}[channel]
				var path:=GROUND+id+"/"+file
				if not ResourceLoader.exists(path):return null
				var tex:=load(path) as Texture2D
				if tex==null or tex.get_width()!=4096 or tex.get_height()!=4096:return null
				material.set_shader_parameter("full_"+role+"_"+channel,tex)
		var source_doc:Variant=JSON.parse_string(FileAccess.get_file_as_string(GROUND+"SOURCE-MATERIALS.json"))
		if not source_doc is Dictionary:return null
		var chroma:Dictionary=source_doc.get("grass_chromaticity",{})
		var gain:Array=chroma.get("channel_gain_normalized_green",[])
		if gain.size()!=3 or not bool(chroma.get("source_diffuse_luminance_preserved",false)):return null
		var gain_v:=Vector3(float(gain[0]),float(gain[1]),float(gain[2]))
		if not gain_v.is_finite() or gain_v.x<.2 or gain_v.z>2.:return null
		material.set_shader_parameter("grass_source_chroma_gain",gain_v)
		material.set_shader_parameter("near_full_pbr",true)
	return material
