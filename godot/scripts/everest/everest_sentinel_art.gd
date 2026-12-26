class_name EverestSentinelArt
extends RefCounted
## Exact uncompressed/encoded RGBA8 hashes on registered source derivatives.
## An incomplete or corrupt optional source pack never activates the shader.
const ROOT:="res://assets/elevation/everest/sentinel/"
const WIDTH:=768
static var cached:Array[Texture2D]=[]
static var source:Dictionary={}
static func enabled()->bool:return "--everest-sentinel-art" in OS.get_cmdline_user_args() and not OS.has_feature("web")
static func load_textures()->Array[Texture2D]:
	if not enabled():return []
	if not cached.is_empty():return cached
	var manifest_path:=ROOT+"everest-sentinel-art.json"
	if not FileAccess.file_exists(manifest_path):return []
	var m=JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if not m is Dictionary or int(m.get("width",0))!=WIDTH:return []
	if m.get("source_post_sha256","")!="84b0fa1d6402ea3f9ffdb7a2041e25a7a19539b8610f725b527520493c1a0df2":return []
	var tex:Array[Texture2D]=[]
	var entries:Dictionary=m.get("encoded_rgba8",{})
	for name in ["everest-sentinel-roles","everest-sentinel-detail"]:
		var entry:Dictionary=entries.get(name,{})
		if entry.is_empty():return []
		var f:=ROOT+str(entry.get("file",""))
		if not FileAccess.file_exists(f) or FileAccess.get_sha256(f)!=str(entry.get("encoded_sha256","")):return []
		var raw:=FileAccess.get_file_as_bytes(f).decompress(WIDTH*WIDTH*4,FileAccess.COMPRESSION_DEFLATE)
		if raw.size()!=WIDTH*WIDTH*4:return []
		var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(raw)
		if h.finish().hex_encode()!=str(entry.get("rgba8_sha256","")):return []
		var image:=Image.create_from_data(WIDTH,WIDTH,false,Image.FORMAT_RGBA8,raw)
		image.generate_mipmaps()
		tex.append(ImageTexture.create_from_image(image))
	cached=tex;source=m
	return cached
