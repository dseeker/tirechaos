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
const LOCAL_SCAN_FLAG:="--dolomite-montanaia-local-scan-material"
const LOCAL_SCAN_ROOT:=ROOT+"local_scan_material_review/"
const LOCAL_SCAN_MANIFEST_SHA:="60644088a96fac9039ee7f396a39b2130fed4aa7c47da0fbfd90bfe1bb602c44"
static var local_scan_textures:Dictionary={}
static func verify_local_scan()->Dictionary:
	if not local_scan_textures.is_empty():return local_scan_textures
	if FileAccess.get_sha256(LOCAL_SCAN_ROOT+"MONTANAIA-LOCAL-SCAN-MATERIAL-MANIFEST.json")!=LOCAL_SCAN_MANIFEST_SHA:return {}
	var manifest=JSON.parse_string(FileAccess.get_file_as_string(LOCAL_SCAN_ROOT+"MONTANAIA-LOCAL-SCAN-MATERIAL-MANIFEST.json"))
	if not manifest is Dictionary or manifest.get("source_photo_sha256","")!="67f2fca564cc319059d46c20530df2cde075fb97f94a4c9d343bd956419ecbf0":return {}
	var loaded:Dictionary={};var info:Array=[]
	for row in manifest.patches:
		for role in ["photo","normal"]:
			var path:String=LOCAL_SCAN_ROOT+str(row[role+"_file"])
			if FileAccess.get_sha256(path)!=str(row[role+"_sha256"]):return {}
			var im:=Image.load_from_file(path)
			if im==null or im.get_width()!=448 or im.get_height()!=448 or im.generate_mipmaps(role=="normal")!=OK:return {}
			var name:String=str(row.name)+"_"+str(role)
			loaded[name]=ImageTexture.create_from_image(im)
			info.append({"name":name,"sha":row[role+"_sha256"],"mipmaps":im.get_mipmap_count(),"extent_m":5.25})
	if loaded.size()!=4:return {}
	local_scan_textures=loaded
	print("MONTANAIA LOCAL SCAN MATERIAL ",JSON.stringify({"verified_manifest":LOCAL_SCAN_MANIFEST_SHA,"source_photo":manifest.source_photo_sha256,"textures":info,"source_credit":manifest.source_credit,"georeferenced_elsewhere":false,"affects_geometry":false}))
	return local_scan_textures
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
	var local:Dictionary={}
	if not OS.has_feature("web") and LOCAL_SCAN_FLAG in OS.get_cmdline_user_args():local=verify_local_scan()
	var m:=ShaderMaterial.new()
	m.shader=load("res://shaders/montanaia_local_scan_material.gdshader") if local.size()==4 else SHADER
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
	if local.size()==4:
		for name in local:m.set_shader_parameter("local_scan_"+name,local[name])
		m.set_shader_parameter("local_scan_material_enabled",true)
	elif not OS.has_feature("web") and LOCAL_SCAN_FLAG in OS.get_cmdline_user_args():push_warning("Montanaia local source-scan material unavailable; prior material retained")
	return m
