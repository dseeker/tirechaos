extends RefCounted
const ROAD=preload("res://scripts/swiss/swiss_last_light_road_layout.gd")
const SOURCE:="res://assets/swiss_last_light/"
const TERRAIN:="res://assets/terrain/"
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
	var material:=ShaderMaterial.new();material.shader=preload("res://shaders/swiss_last_light_road_terrain.gdshader")
	for parameter in paths:
		if not ResourceLoader.exists(paths[parameter]):return null
		var resource:=load(paths[parameter]) as Texture2D
		if resource==null:return null
		material.set_shader_parameter(parameter,resource)
	return material
