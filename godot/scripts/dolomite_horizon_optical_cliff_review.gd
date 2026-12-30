extends RefCounted
## Default-OFF exact southeast exposed-rock optical/source review. Generic
## licensed CC0 cliff scan material analogue, never mapped geology. No
## geometry, physics, photo-as-albedo, Web/mobile or saved setting change.
const FLAG:="--dolomite-horizon-optical-cliff-review"
const NEGATIVE:="--no-dolomite-horizon-optical-cliff-review"
const PATH:="res://assets/elevation/dolomite_horizon_optical_cliff/"
const MANIFEST:=PATH+"manifest.json"
const MANIFEST_SHA:="ffc76c11479cc1ab2d195c3deca4d835ff1625f9a4483a42cb2a26ae54c28976"
const MASK_FILE:=PATH+"southeast_optical_cliff_mask_rgba.bin"
const MASK_PACKED_SHA:="c503dccbaf8d8bad2b068608dae3d0b740318f5aee82ba0cae5e93c2ef138909"
const MASK_RAW_SHA:="6152ab3ef6b050bacaaebb832e2b7e9403055a058a93e8642bc312b68d8ad872"
const MASK_PACKED_BYTES:=315368
const MASK_RAW_BYTES:=4194304
const SIZE:=1024
const SHADER_PATH:="res://shaders/dolomite_geographic_horizon_optical_cliff_review.gdshader"
const SCAN:={
	"optical_cliff_albedo":["res://assets/terrain/marble_cliff_03_albedo.jpg","bfd6d3c0ccb10bd9c8d0d6a2383c678a1741603fd28df1bbc710098bebb30a28"],
	"optical_cliff_normal":["res://assets/terrain/marble_cliff_03_normal.jpg","205321bb1e4c02b5aeed946354f49549d5731b04d6b04c90c88831c9ff20f5a1"],
	"optical_cliff_roughness":["res://assets/terrain/marble_cliff_03_roughness.jpg","bba3c0183f4e63613d5c1de08be8c794b68c1e5a993ae1333292b8cf755f36df"]}
static func requested(args:PackedStringArray=OS.get_cmdline_user_args())->bool:
	return FLAG in args and NEGATIVE not in args
static func native_policy(args:PackedStringArray,web:bool,mobile:bool,renderer:String,device:bool)->bool:
	return requested(args) and not web and not mobile and renderer=="forward_plus" and device and WorldPreviewProfile.dolomite_geographic_active(args,web) and WorldPreviewProfile.enabled("--dolomite-survey-geographic-horizon",args,false,web) and WorldPreviewProfile.enabled("--dolomite-survey-geographic-landcover",args,false,web)
static func digest(data:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(data);return h.finish().hex_encode()
static func source_image()->Image:
	# The mask is linear RGBA data, not a photograph or source_color.
	if not FileAccess.file_exists(MANIFEST) or FileAccess.get_sha256(MANIFEST)!=MANIFEST_SHA:return null
	var m:Variant=JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not m is Dictionary or int(m.get("width",0))!=SIZE or int(m.get("height",0))!=SIZE or int(m.get("encoded_bytes",0))!=MASK_PACKED_BYTES or int(m.get("raw_bytes",0))!=MASK_RAW_BYTES or m.get("encoded_sha256","")!=MASK_PACKED_SHA or m.get("raw_sha256","")!=MASK_RAW_SHA:return null
	if not FileAccess.file_exists(MASK_FILE):return null
	var packed:=FileAccess.get_file_as_bytes(MASK_FILE)
	if packed.size()!=MASK_PACKED_BYTES or digest(packed)!=MASK_PACKED_SHA:return null
	var raw:=packed.decompress(MASK_RAW_BYTES,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=MASK_RAW_BYTES or digest(raw)!=MASK_RAW_SHA:return null
	var image:=Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RGBA8,raw)
	if image==null or image.get_size()!=Vector2i(SIZE,SIZE) or image.get_format()!=Image.FORMAT_RGBA8 or digest(image.get_data())!=MASK_RAW_SHA:return null
	return image
static func configure(material:ShaderMaterial)->Dictionary:
	# No source data read, new shader load or texture allocation unless the
	# named native review and real Forward+ device are actually available.
	if not requested():return {"active":false,"reason":"review not requested"}
	if not native_policy(OS.get_cmdline_user_args(),OS.has_feature("web"),OS.has_feature("mobile"),RenderingServer.get_current_rendering_method(),RenderingServer.get_rendering_device()!=null):
		return {"active":false,"reason":"native named optical review not active"}
	var image:=source_image()
	if image==null:return {"active":false,"reason":"exact source mask unavailable"}
	var scan:Dictionary={}
	for k in SCAN:
		var path:String=SCAN[k][0]
		# Raw original JPEG source is verified when available (editor source).
		# Native PCK stores imported texture resources instead of original JPEG;
		# its exact source build is pinned, and actual imported dimensions and
		# path still qualify here. Do not fetch or create substitute textures.
		if FileAccess.file_exists(path) and FileAccess.get_sha256(path)!=SCAN[k][1]:return {"active":false,"reason":"source scan checksum mismatch"}
		var texture:=load(path) as Texture2D
		if texture==null or texture.resource_path!=path or texture.get_size()!=Vector2(2048,2048):return {"active":false,"reason":"actual licensed scan resource unavailable"}
		scan[k]=texture
	var shader:=load(SHADER_PATH) as Shader
	if shader==null:return {"active":false,"reason":"review shader unavailable"}
	if image.generate_mipmaps()!=OK:return {"active":false,"reason":"data texture mip preparation unavailable"}
	var mask:=ImageTexture.create_from_image(image)
	if mask==null:return {"active":false,"reason":"actual data texture allocation failed"}
	# Install only after every source/scan requirement qualified. Caller sets
	# the unchanged original geographic uniforms afterwards.
	material.shader=shader
	material.set_shader_parameter("optical_cliff_mask",mask)
	for k in scan:material.set_shader_parameter(k,scan[k])
	return {"active":true,"source_manifest_sha256":MANIFEST_SHA,"source_raw_sha256":MASK_RAW_SHA,"mask_size":[SIZE,SIZE],"generic_scan_analogue":true,"no_geology_claim":true,"no_collisions_changed":true}
