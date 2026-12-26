class_name HighlandRegionalScanArt
extends RefCounted
## The source images are CC0 independent photographic material proxies. Never a Highlands ortho image.
const ROOT:="res://assets/highland_source_scans/"
const MANIFEST_SHA:="827253b500357e48a70ef8c87aaf27b3063c2b5dad2ab4a45586f83cf4e79516"
const ROLES:=["grass","heath","wet","rock","scree","macro_grass","macro_rock","macro_crag"]
const METRES:=[2.51,2.,1.3,3.,3.,15.,50.,80.]
var maps:Dictionary={}
var status:="not loaded"
static func allowed()->bool:
	return not OS.has_feature("web") and "--highland-regional-scan-art" in OS.get_cmdline_user_args()
func configure()->bool:
	if not allowed():return false
	if not FileAccess.file_exists(ROOT+"SOURCES.json") or FileAccess.get_sha256(ROOT+"SOURCES.json")!=MANIFEST_SHA:status="source manifest missing or changed";return false
	var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"SOURCES.json"))
	if not manifest is Dictionary or manifest.get("license")!="CC0-1.0":status="invalid source manifest";return false
	var indexed:Dictionary={}
	for row in manifest.files:indexed[row.file]=row
	for channel in ["diff","normal","arm"]:
		var layers:Array[Image]=[]
		for i in ROLES.size():
			var filename:String=ROLES[i]+"_"+channel+".jpg"
			if not indexed.has(filename):status="missing original source "+filename;return false
			var item:Dictionary=indexed[filename]
			if absf(float(item.metric_span_m)-METRES[i])>.0001 or FileAccess.get_sha256(ROOT+filename)!=item.sha256:status="source map checksum or physical scale mismatch "+filename;return false
			var img:=Image.load_from_file(ROOT+filename)
			if img==null or img.get_size()!=Vector2i(2048,2048):status="invalid original 2K map "+filename;return false
			img.convert(Image.FORMAT_RGBA8);img.generate_mipmaps(channel=="normal");layers.append(img)
		var array:=Texture2DArray.new()
		if array.create_from_images(layers)!=OK:status="texture array create failed "+channel;return false
		maps["scan_"+channel]=array
	status="verified 8 original metric CC0 photographic PBR material layers"
	return true
func material(exterior:bool)->ShaderMaterial:
	if maps.size()!=3:return null
	var m:=ShaderMaterial.new()
	m.shader=preload("res://shaders/highland_regional_scan_exterior.gdshader") if exterior else preload("res://shaders/highland_regional_scan.gdshader")
	for key in maps:m.set_shader_parameter(key,maps[key])
	return m
