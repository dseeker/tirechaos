extends RefCounted
const ROAD=preload("res://scripts/swiss/swiss_last_light_road_layout.gd")
const COVER=preload("res://scripts/swiss/swiss_last_light_measured_cover.gd")
const SOURCE:="res://assets/swiss_last_light/"
const TERRAIN:="res://assets/terrain/"
const GROUND:="res://assets/swiss_last_light_ground/"
const GROUND_FLAG:="--swiss-last-light-ground-cover"
const NEUTRAL_FLAG:="--swiss-last-light-neutral-gravel"
const NEUTRAL_ID:="gravel_floor_02"
static func neutral_gravel()->bool:return COVER.enabled() and NEUTRAL_FLAG in OS.get_cmdline_user_args()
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
	# The original road material remains the default. Native measured-cover
	# R5 replaces only these original gray aggregate source samplers, with
	# the same material projection, shaders, pipeline and physical geometry.
	if neutral_gravel():
		paths["gravel_color"]=GROUND+NEUTRAL_ID+"/diff.jpg"
		paths["gravel_normal"]=GROUND+NEUTRAL_ID+"/nor_gl.jpg"
		paths["gravel_arm"]=GROUND+NEUTRAL_ID+"/arm.jpg"
	var material:=ShaderMaterial.new();material.shader=load("res://shaders/swiss_last_light_road_ground_pbr.gdshader") if upgraded() else preload("res://shaders/swiss_last_light_road_terrain.gdshader")
	for parameter in paths:
		if not ResourceLoader.exists(paths[parameter]):return null
		var resource:=load(paths[parameter]) as Texture2D
		if resource==null:return null
		material.set_shader_parameter(parameter,resource)
	if COVER.enabled():
		var measured:=COVER.verified_texture()
		if measured==null:return null
		material.set_shader_parameter("source_road_mask",measured)
	if upgraded():
		# Every role uses the same original 2m provider footprint and actual
		# 4K diffuse/GL normal/ARM/height. No synthesized surface or elevation.
		for role in ["gravel","forest","grass"]:
			var id:String={"gravel":NEUTRAL_ID if neutral_gravel() else "gravel_road","forest":"forrest_ground_03","grass":"leafy_grass"}[role]
			for channel in ["color","normal","arm","height","roughness"]:
				var file:String={"color":"diff.jpg","normal":"nor_gl.jpg","arm":"arm.jpg","height":"disp.png","roughness":"rough.jpg"}[channel]
				var path:=GROUND+id+"/"+file
				if not ResourceLoader.exists(path):return null
				var tex:=load(path) as Texture2D
				if tex==null or tex.get_width()!=4096 or tex.get_height()!=4096:return null
				material.set_shader_parameter("full_"+role+"_"+channel,tex)
		var leaf_mask:=load(GROUND+"leafy_grass/mask.png") as Texture2D
		if leaf_mask==null or leaf_mask.get_width()!=4096 or leaf_mask.get_height()!=4096:return null
		material.set_shader_parameter("full_grass_leaf_mask",leaf_mask)
		var leaf_doc:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROAD.FOLDER+"grass_source_leaf_pigment.json"))
		if not leaf_doc is Dictionary or int(leaf_doc.get("valid_samples",0))!=58019:return null
		var ref:Array=leaf_doc.get("median_linear_srgb",[])
		if ref.size()!=3:return null
		var leaf_rgb:=Vector3(float(ref[0]),float(ref[1]),float(ref[2]))
		if not leaf_rgb.is_finite() or leaf_rgb.y<=leaf_rgb.x or leaf_rgb.z>=leaf_rgb.y:return null
		material.set_shader_parameter("source_leaf_pigment",leaf_rgb)
		material.set_shader_parameter("near_full_pbr",true)
	return material
