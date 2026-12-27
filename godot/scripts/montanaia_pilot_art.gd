class_name MontanaiaPilotArt
extends RefCounted
## Georegistered optical material + original licensed project PBR scan sets.
const ROOT:=MontanaiaPilotField.ROOT
const SHADER=preload("res://shaders/montanaia_pilot.gdshader")
const SCANS:={"scree":"rock_ground_02","cliff":"marble_cliff_03","meadow":"leafy_grass"}
const NATIVE_ORTHO_FLAG:="--dolomite-montanaia-native-ortho"
const NATIVE_ORTHO_ROOT:=ROOT+"native_ortho_review/"
const NATIVE_ORTHO_MANIFEST_SHA:="c829503682f1e212dc76549c693c7172bf552de7fe2681142e1e83f4a12d370a"
const NATIVE_ORTHO_PNG_SHA:="7240251b7c46e9602c388508fc73f2bc81058c013016b1e290ce121798b1fb71"
const NATIVE_ORTHO_RGBA_SHA:="8feeeb593044d6916d1eb97aa115c784d50ec38aa34ed16a4335b8ce301e7980"
const HABITAT_FLAG:="--dolomite-montanaia-habitat"
const HABITAT_ROOT:=ROOT+"habitat_review/"
const HABITAT_MANIFEST_SHA:="dd196a71c41b16e1f6798ebe13c51ec220e615099043b4523d4a935d3c24235c"
const HABITAT_PNG_SHA:="358a2cc911699206fe6c744e6b6ab835988c6c2755c854e5c0429ce0cbdfee51"
const HABITAT_RGBA_SHA:="7eaa588b4cf10126ede3c92fed75104c37881d63ec5da9b15507ee68d9ea50cf"
static var habitat_texture:ImageTexture
static func verify_habitat()->ImageTexture:
	if habitat_texture!=null:return habitat_texture
	if FileAccess.get_sha256(HABITAT_ROOT+"HABITAT-MANIFEST.json")!=HABITAT_MANIFEST_SHA:return null
	var path:=HABITAT_ROOT+"montanaia-authentic-habitat-role.png"
	if FileAccess.get_sha256(path)!=HABITAT_PNG_SHA:return null
	var im:=Image.load_from_file(path)
	if im==null or im.get_width()!=1300 or im.get_height()!=1300 or im.get_format()!=Image.FORMAT_RGBA8:return null
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(im.get_data())
	if h.finish().hex_encode()!=HABITAT_RGBA_SHA:return null
	if im.generate_mipmaps()!=OK:return null
	habitat_texture=ImageTexture.create_from_image(im)
	print("MONTANAIA HABITAT SOURCE ",JSON.stringify({"verified_manifest":HABITAT_MANIFEST_SHA,"verified_png":HABITAT_PNG_SHA,"decoded_rgba":HABITAT_RGBA_SHA,"size":[1300,1300],"mipmaps":im.get_mipmap_count(),"source_scale":"1:10000","area_m2":6002087.764869273,"affects_geometry":false}))
	return habitat_texture
static var native_ortho_texture:ImageTexture
static func verify_native_ortho()->ImageTexture:
	if native_ortho_texture!=null:return native_ortho_texture
	if FileAccess.get_sha256(NATIVE_ORTHO_ROOT+"NATIVE-ORTHO-CHROMA-MANIFEST.json")!=NATIVE_ORTHO_MANIFEST_SHA:return null
	var path:=NATIVE_ORTHO_ROOT+"montanaia-native-ortho-chroma.png"
	if FileAccess.get_sha256(path)!=NATIVE_ORTHO_PNG_SHA:return null
	var im:=Image.load_from_file(path)
	if im==null or im.get_width()!=2400 or im.get_height()!=2400 or im.get_format()!=Image.FORMAT_RGBA8:return null
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(im.get_data())
	if hash.finish().hex_encode()!=NATIVE_ORTHO_RGBA_SHA:return null
	if im.generate_mipmaps()!=OK:return null
	native_ortho_texture=ImageTexture.create_from_image(im)
	print("MONTANAIA NATIVE ORTHO SOURCE ",JSON.stringify({"verified_manifest":NATIVE_ORTHO_MANIFEST_SHA,"verified_png":NATIVE_ORTHO_PNG_SHA,"decoded_rgba":NATIVE_ORTHO_RGBA_SHA,"size":[im.get_width(),im.get_height()],"mipmaps":im.get_mipmap_count(),"source_pixels":144000000,"valid_source_pixels":141370177,"bounds_world":[-570,-467,630,733],"measured_source_cells":5760000,"source_area_m2":1440000,"affects_geometry":false}))
	return native_ortho_texture
static func make_material(profile:MontanaiaPilotTerrain)->ShaderMaterial:
	var m:=ShaderMaterial.new();m.shader=SHADER
	m.set_shader_parameter("source_origin",profile.field.origin)
	var launch:Array=profile.field.manifest.launch_absolute_e_n
	m.set_shader_parameter("detail_origin",Vector2(306160.0-float(launch[0])-12.0,float(launch[1])-5141234.0))
	m.set_shader_parameter("geo_palette",load(ROOT+"montanaia-material-palette.jpg"))
	m.set_shader_parameter("geo_mask",load(ROOT+"montanaia-material-mask.png"))
	m.set_shader_parameter("geo_detail",load(ROOT+"montanaia-near-detail.png"))
	for role in SCANS:
		for channel in ["albedo","normal","roughness"]:
			m.set_shader_parameter(role+"_"+("rough" if channel=="roughness" else channel),load("res://assets/terrain/%s_%s.jpg"%[SCANS[role],channel]))
	# Native-only opt-in. The source is independent of surveyed physics; missing
	# or corrupt data must retain the exact default material.
	if not OS.has_feature("web") and NATIVE_ORTHO_FLAG in OS.get_cmdline_user_args():
		var tex:=verify_native_ortho()
		if tex!=null:
			m.set_shader_parameter("native_ortho_chroma",tex)
			m.set_shader_parameter("native_ortho_chroma_enabled",true)
		else:push_warning("Montanaia native orthophoto review unavailable; existing material retained")
	if not OS.has_feature("web") and HABITAT_FLAG in OS.get_cmdline_user_args():
		var habitat:=verify_habitat()
		if habitat!=null:
			m.set_shader_parameter("authentic_habitat_role",habitat)
			m.set_shader_parameter("authentic_habitat_enabled",true)
		else:push_warning("Montanaia habitat review unavailable; existing material retained")
	return m
