class_name DolomiteSurveyWallMaterial
extends RefCounted
## Desktop-only optional actual source material and full geographic detail.
## Texture arrays retain per-source independent mip chains; no height edits.
const WALL:="res://assets/elevation/dolomite_survey_wall/"
const WHOLE:="res://assets/elevation/dolomite_survey_whole_ortho/"
const SHADER:="res://shaders/dolomite_survey_directional_wall.gdshader"
static var cached_color:Texture2DArray
static var cached_surface:Texture2DArray
static func wants_whole()->bool:
	return not OS.has_feature("web") and "--dolomite-survey-whole-ortho" in OS.get_cmdline_user_args() and ResourceLoader.exists(WHOLE+"schlern_playable_ortho_125cm_detail_luma.png") and ResourceLoader.exists(WHOLE+"schlern_playable_ortho_125cm.jpg") and ResourceLoader.exists(SHADER)
static func wants_wall()->bool:
	if OS.has_feature("web") or "--dolomite-survey-directional-strata" not in OS.get_cmdline_user_args() or not ResourceLoader.exists(SHADER):return false
	for id in ["rock038","rock045"]:
		for role in ["color_height","surface"]:
			if not ResourceLoader.exists(WALL+id+"_"+role+".png"):return false
	return true
static func _array(role:String)->Texture2DArray:
	var images:Array[Image]=[]
	for id in ["rock038","rock045"]:
		var tex:=load(WALL+id+"_"+role+".png") as Texture2D
		if tex==null:return null
		var im:=tex.get_image()
		if im==null or im.is_empty():return null
		if im.is_compressed():im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		if not im.has_mipmaps():im.generate_mipmaps()
		images.append(im)
	var result:=Texture2DArray.new()
	return result if result.create_from_images(images)==OK else null
static func bind_wall(m:ShaderMaterial)->bool:
	if cached_color==null:cached_color=_array("color_height")
	if cached_surface==null:cached_surface=_array("surface")
	if cached_color==null or cached_surface==null:return false
	m.set_shader_parameter("wall_color_height",cached_color);m.set_shader_parameter("wall_surface",cached_surface);return true
