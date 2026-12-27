class_name HighlandSourceEcotones
extends RefCounted
## Visual-only source role transitions. Original observed class/placement maps untouched.
const FLAG="--highland-source-ecotones"
const ROOT="res://assets/elevation/highland_ecotone/"
const MANIFEST_SHA="4c76a462620f58a912c040ecba50a22b60a71d06e7ae87e91b2aa6c89802d372"
var mat_maps:Dictionary={}
var cpu_images:Dictionary={}
var manifest:Dictionary={}
var leaf_rgb:=Vector3.ZERO
var status:="not loaded"
static func allowed()->bool:return not OS.has_feature("web") and FLAG in OS.get_cmdline_user_args()
func configure()->bool:
	if not FileAccess.file_exists(ROOT+"manifest.json") or FileAccess.get_sha256(ROOT+"manifest.json")!=MANIFEST_SHA:status="source ecotone manifest mismatch";return false
	var m:Variant=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"manifest.json"))
	if not m is Dictionary or m.source_DTM_SHA256!="42af5e89998f09d538021396cadc52ff845115ad983128f13aae57e392a0c97c" or m.source_local_class_sha256!="04e8ab14cf21f235e8b80df283268e80c993832ca625559f44db4e42482ba10e":status="invalid source role manifest";return false
	for row in m.maps:
		var path:String=ROOT+row.file
		var img:Image
		if ResourceLoader.exists(path):
			var imported:Texture2D=load(path)
			if imported!=null:img=imported.get_image()
		if img==null and FileAccess.file_exists(path):img=Image.load_from_file(path)
		if img!=null and img.is_compressed() and img.decompress()!=OK:status="bad derived role map compression";return false
		if img!=null:img.clear_mipmaps()
		if img==null or img.get_size()!=Vector2i(row.size[0],row.size[1]):status="invalid derived role map";return false
		img.convert(Image.FORMAT_RGBA8)
		var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(img.get_data())
		if h.finish().hex_encode()!=row.pixel_sha256 or float(row.max_role_mass_absolute_delta)>.001:status="derived role pixel or mass mismatch";return false
		cpu_images[str(row.file).get_basename()]=img.duplicate()
		img.generate_mipmaps();mat_maps[str(row.file).get_basename()]=ImageTexture.create_from_image(img)
	for row in m.leaf_atlases:
		if FileAccess.file_exists("res://"+str(row.file)) and FileAccess.get_sha256("res://"+str(row.file))!=row.sha256:status="botanical source bytes mismatch";return false
	leaf_rgb=Vector3(m.leaf_linear_rgb[0],m.leaf_linear_rgb[1],m.leaf_linear_rgb[2]);manifest=m
	status="verified visual-only original role transitions and original source leaf proxy"
	return mat_maps.size()==2
func apply(material:ShaderMaterial,exterior:bool)->void:
	material.set_shader_parameter("source_ecotones",true)
	material.set_shader_parameter("source_leaf_linear_rgb",leaf_rgb)
	material.set_shader_parameter("habitat_weights",mat_maps.habitat_weights)
	if exterior:material.set_shader_parameter("exterior_habitat_weights",mat_maps.exterior_habitat_weights)
func snapshot()->Dictionary:
	return {"status":status,"manifest_sha256":MANIFEST_SHA,"map_count":mat_maps.size(),"leaf_linear_rgb":str(leaf_rgb),"maps":manifest.get("maps",[]),"original_class_and_placement_unchanged":true}
