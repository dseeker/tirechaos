class_name DolomiteGeographicLandcover
extends RefCounted
## Official class-fraction maps, native visual opt-in only. Data channels
## have no sRGB transform and are verified before texture construction.
const PATH:="res://assets/elevation/dolomite_geographic_horizon/"
const LANDCOVER_MANIFEST:=PATH+"worldcover_2021.json"
static var cached_landcover:Array[Texture2D]=[]
static func landcover_allowed()->bool:
	return not OS.has_feature("web") and "--dolomite-survey-geographic-horizon" in OS.get_cmdline_user_args() and "--dolomite-survey-geographic-landcover" in OS.get_cmdline_user_args()
static func decoded()->Array[PackedByteArray]:
	if not landcover_allowed():return []
	if not FileAccess.file_exists(LANDCOVER_MANIFEST):return []
	var m=JSON.parse_string(FileAccess.get_file_as_string(LANDCOVER_MANIFEST))
	if not m is Dictionary or not m.has("output") or not m.has("grid"):return []
	if m.output.size()!=2 or m.grid.crs!="EPSG:25832" or m.grid["size"].size()!=2 or int(m.grid["size"][0])!=1000 or int(m.grid["size"][1])!=1000 or float(m.grid.cell_m)!=80.0 or absf(float(m.grid.world_origin_e_n[0])-697539.5000008999)>.001 or absf(float(m.grid.world_origin_e_n[1])-5154144.999878633)>.001:return []
	var images:Array[PackedByteArray]=[]
	for i in 2:
		var entry:Dictionary=m.output[i];var file:=PATH+"worldcover_2021_%d_rgba.bin"%i
		if entry.file!=file.get_file() or int(entry.raw_bytes)!=4000000 or not FileAccess.file_exists(file) or FileAccess.get_sha256(file)!=str(entry.encoded_sha256):return []
		var raw:=FileAccess.get_file_as_bytes(file).decompress(4000000,FileAccess.COMPRESSION_DEFLATE)
		if raw.size()!=4000000:return []
		var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256);digest.update(raw)
		if digest.finish().hex_encode()!=str(entry.raw_sha256):return []
		images.append(raw)
	return images
static func images()->Array[Texture2D]:
	if not landcover_allowed():return []
	if cached_landcover.size()==2:return cached_landcover
	var raw:=decoded()
	if raw.size()!=2:return []
	for data in raw:
		var image:=Image.create_from_data(1000,1000,false,Image.FORMAT_RGBA8,data)
		image.generate_mipmaps();cached_landcover.append(ImageTexture.create_from_image(image))
	return cached_landcover
