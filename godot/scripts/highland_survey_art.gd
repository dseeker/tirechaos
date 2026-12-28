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
var observed:=false
var regional_scan:HighlandRegionalScanArt
var source_ecotones:HighlandSourceEcotones
var sentinel_chroma:HighlandSentinelChroma
var observed_images:Dictionary={}
var observed_textures:Dictionary={}
var bng_launch:=Vector2.ZERO
const OBSERVED_ROOT:="res://assets/elevation/highland_observed_art/"
static func active(p:Variant)->bool:
	return p!=null and p.has_method("highland_survey_snapshot") and ("--highland-survey-habitat" in OS.get_cmdline_user_args() or (not OS.has_feature("web") and "--highland-observed-habitat" in OS.get_cmdline_user_args()))
func configure(p:Variant)->bool:
	observed=not OS.has_feature("web") and "--highland-observed-habitat" in OS.get_cmdline_user_args()
	var root:=OBSERVED_ROOT if observed else ROOT
	var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(root+"habitat_manifest.json"))
	if not manifest is Dictionary or manifest.get("exact_float32_source_sha256","")!=p.get("field").manifest.get("original_float32_le_sha256",""):status="source hash mismatch";return false
	if observed:
		if manifest.schema!=2 or manifest.local.pixel_sha256!="04e8ab14cf21f235e8b80df283268e80c993832ca625559f44db4e42482ba10e" or manifest.exterior.pixel_sha256!="b0f37e3e83828d3a89e6f47a112f93c3675afb6dd909d2133132d69c051d1757":status="observed source mismatch";return false
		bng_launch=Vector2(manifest.launch_easting_northing[0],manifest.launch_easting_northing[1])
	var bounds:Rect2=p.call("surveyed_apron_bounds")
	lower=bounds.position;span=bounds.size
	for row in manifest.maps:
		var path:String=root+row.file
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
		img.convert(Image.FORMAT_RGBA8 if row.mode=="RGBA" else (Image.FORMAT_L8 if row.mode=="L" else Image.FORMAT_RGB8))
		var checksum:=HashingContext.new();checksum.start(HashingContext.HASH_SHA256);checksum.update(img.get_data())
		if img.get_width()!=int(row.size[0]) or img.get_height()!=int(row.size[1]) or checksum.finish().hex_encode()!=row.pixel_sha256:status="habitat pixel checksum mismatch "+path;return false
		var key:String=row.file.get_basename()
		if key in ["eunis_classes","exterior_habitat_weights","exterior_validity"]:
			observed_images[key]=img
			var outer:Image=img.duplicate();outer.generate_mipmaps();observed_textures[key]=ImageTexture.create_from_image(outer)
			continue
		size=img.get_size();images[key]=img
		var mip:Image=img.duplicate();mip.generate_mipmaps();textures[key]=ImageTexture.create_from_image(mip)
	if observed and observed_images.size()!=3:status="missing observed source maps";return false
	if observed and HighlandRegionalScanArt.allowed():
		var scan:=HighlandRegionalScanArt.new()
		if not scan.configure():status=scan.status;return false
		regional_scan=scan
		if HighlandSourceEcotones.allowed():
			var visual:=HighlandSourceEcotones.new()
			if not visual.configure():status=visual.status;return false
			source_ecotones=visual
			print("HIGHLAND SOURCE ECOTONES ",JSON.stringify(visual.snapshot()))
		if HighlandSentinelChroma.allowed():
			var chroma:=HighlandSentinelChroma.new()
			if chroma.configure(str(manifest.exact_float32_source_sha256)):
				sentinel_chroma=chroma
				print("HIGHLAND SENTINEL CHROMA ",JSON.stringify(chroma.snapshot()))
			else:
				print("HIGHLAND SENTINEL CHROMA FALLBACK ",JSON.stringify(chroma.snapshot()))
	status="verified NatureScot observed-classification habitat" if observed else "verified exact-source habitat data"
	return true
func class_at(p:Vector2)->int:
	if not observed or not observed_images.has("eunis_classes"):return -1
	var cell:=Vector2i(floori((p.x+bng_launch.x+12.-213470.)/10.),floori((758010.-bng_launch.y+p.y)/10.))
	var img:Image=observed_images["eunis_classes"]
	if not Rect2i(Vector2i.ZERO,img.get_size()).has_point(cell):return -1
	return roundi(img.get_pixelv(cell).r*255.)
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
	if regional_scan!=null and not OS.has_feature("web"):
		var source_mat:=regional_scan.material(false)
		if source_mat==null:return null
		for k in textures:source_mat.set_shader_parameter(k,textures[k])
		source_mat.set_shader_parameter("source_min",lower);source_mat.set_shader_parameter("source_span",span);source_mat.set_shader_parameter("source_size",Vector2(size))
		if source_ecotones!=null:source_ecotones.apply(source_mat,false)
		if sentinel_chroma!=null:sentinel_chroma.apply(source_mat)
		return source_mat
	var m:=ShaderMaterial.new()
	m.shader=preload("res://shaders/highland_observed_habitat.gdshader") if observed and not web else (preload("res://shaders/highland_survey_habitat_web.gdshader") if web else preload("res://shaders/highland_survey_habitat.gdshader"))
	if observed and not web:m.set_shader_parameter("measured_cliff_normals",false)
	for k in textures:m.set_shader_parameter(k,textures[k])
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

