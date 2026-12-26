class_name HighlandSurveyArt
extends RefCounted
## Source-informed habitat, not observed vegetation. Entirely cosmetic, exact DTM untouched.
const ROOT:="res://assets/elevation/highland_survey_art/"
var images:Dictionary={}
var textures:Dictionary={}
var lower:=Vector2.ZERO
var span:=Vector2.ONE
var size:=Vector2i.ZERO
var status:="unloaded"
static func active(p:Variant)->bool:
	return p!=null and p.has_method("highland_survey_snapshot") and "--highland-survey-habitat" in OS.get_cmdline_user_args()
static func summer_moor_enabled()->bool:
	# Desktop Forward+ only; neither this profile nor its plant expansion
	# can be enabled in the Web/Compatibility renderer.
	return not WebProfile.compatibility() and "--highland-survey-summer-moor" in OS.get_cmdline_user_args()
func configure(p:Variant)->bool:
	var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"habitat_manifest.json"))
	if not manifest is Dictionary or manifest.get("exact_float32_source_sha256","")!=p.get("field").manifest.get("original_float32_le_sha256",""):status="source hash mismatch";return false
	var bounds:Rect2=p.call("surveyed_apron_bounds")
	lower=bounds.position;span=bounds.size
	for row in manifest.maps:
		var path:String=ROOT+row.file
		# Imported lossless raw data is the normal path, also on exported
		# builds. Unimported PNG fallback is only for isolated source QA.
		var img:Image
		if ResourceLoader.exists(path):
			var imported:Texture2D=load(path)
			if imported!=null:img=imported.get_image()
		if img==null and FileAccess.file_exists(path):img=Image.load_from_file(path)
		if img==null:status="missing habitat data "+path;return false
		if img.is_compressed() and img.decompress()!=OK:status="bad compressed habitat image";return false
		img.clear_mipmaps()
		img.convert(Image.FORMAT_RGBA8 if row.mode=="RGBA" else Image.FORMAT_RGB8)
		var checksum:=HashingContext.new();checksum.start(HashingContext.HASH_SHA256);checksum.update(img.get_data())
		if img.get_width()!=int(row.size[0]) or img.get_height()!=int(row.size[1]) or checksum.finish().hex_encode()!=row.pixel_sha256:status="habitat pixel checksum mismatch "+path;return false
		var key:String=row.file.get_basename()
		size=img.get_size();images[key]=img
		var mip:Image=img.duplicate();mip.generate_mipmaps();textures[key]=ImageTexture.create_from_image(mip)
	status="verified exact-source habitat data"
	return true
func sample(key:String,p:Vector2)->Color:
	if not images.has(key):return Color()
	var img:Image=images[key]
	var q:Vector2=((p-lower)/span).clamp(Vector2.ZERO,Vector2.ONE)*Vector2(size-Vector2i.ONE)
	var x:=mini(floori(q.x),size.x-2);var y:=mini(floori(q.y),size.y-2)
	return img.get_pixel(x,y).lerp(img.get_pixel(x+1,y),q.x-x).lerp(img.get_pixel(x,y+1).lerp(img.get_pixel(x+1,y+1),q.x-x),q.y-y)
func _source_texture(path:String)->Texture2D:
	if ResourceLoader.exists(path):
		var imported:Texture2D=load(path)
		if imported!=null:return imported
	if FileAccess.file_exists(path):
		var img:=Image.load_from_file(path)
		if img!=null and not img.is_empty():img.generate_mipmaps();return ImageTexture.create_from_image(img)
	return null
func material(web:bool)->ShaderMaterial:
	if textures.size()!=4:return null
	var m:=ShaderMaterial.new()
	m.shader=preload("res://shaders/highland_survey_habitat_web.gdshader") if web else preload("res://shaders/highland_survey_habitat.gdshader")
	for k in textures:m.set_shader_parameter(k,textures[k])
	m.set_shader_parameter("summer_moor",not web and summer_moor_enabled())
	m.set_shader_parameter("source_min",lower);m.set_shader_parameter("source_span",span);m.set_shader_parameter("source_size",Vector2(size))
	var t:="res://assets/terrain/";var i:="res://assets/irish_surface/"
	var bases:Dictionary={"grass":t+"damp_field","heath":t+"regional_withered","sparse":i+"sparse_grass","wet":t+"highland_survey/wet_mud","mossy":t+"highland_survey/mossy_rock","dark_rock":t+"caldera_dark_rock","scree":t+"rock_ground_02"}
	for k in bases:
		var tex:=_source_texture(bases[k]+"_albedo.jpg")
		if tex==null:status="missing actual photographic source "+str(k);return null
		m.set_shader_parameter(k+"_color",tex)
	if not web:
		for k in ["grass","heath","wet","mossy","scree"]:
			var n:=_source_texture(bases[k]+"_normal.jpg")
			var orm:=_source_texture(bases[k]+("_roughness.jpg" if k in ["grass","scree"] else "_orm.jpg"))
			if n==null or orm==null:status="missing physical source maps "+k;return null
			m.set_shader_parameter(k+"_normal",n);m.set_shader_parameter(k+"_orm",orm)
	return m
