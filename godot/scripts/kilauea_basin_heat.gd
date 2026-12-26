class_name KilaueaBasinHeat
extends RefCounted
## Fictional coherent hot crust region independently derived from measured
## connected lower-quarter basin. Never used as a height source.
const FLAG:="--kilauea-basin-heat"
const ROOT:="res://assets/elevation/kilauea_survey/"
var values:=PackedFloat32Array()
var manifest:Dictionary={}
var origin:=Vector2.ZERO
var width:=0
var height_count:=0
var status:="unloaded"
var texture:ImageTexture
func initialize(source_hash:String)->bool:
	var m=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"basin_heat_manifest.json"))
	if not m is Dictionary or str(m.source_float32_sha256)!=source_hash or not m.authored_not_observed_lava:status="bad/mismatched authored basin manifest";return false
	width=int(m.width);height_count=int(m.height);origin=Vector2(m.origin_world_xz[0],m.origin_world_xz[1])
	if width!=396 or height_count!=283 or int(m.grid_step_m)!=2:status="unexpected authored basin grid";return false
	if FileAccess.get_sha256(ROOT+"basin_heat_sdf.bin")!=str(m.compressed_sha256):status="bad compressed checksum";return false
	var raw:=FileAccess.get_file_as_bytes(ROOT+"basin_heat_sdf.bin").decompress(width*height_count*4,FileAccess.COMPRESSION_DEFLATE)
	if raw.size()!=width*height_count*4:status="wrong raw size";return false
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(raw)
	if hash.finish().hex_encode()!=str(m.raw_float32_sha256):status="bad raw checksum";return false
	manifest=m;values=raw.to_float32_array()
	status="verified authored basin field"
	return true
func distance_at(p:Vector2)->float:
	var uv:=(p-origin)/2.0
	if values.is_empty() or uv.x<0.0 or uv.y<0.0 or uv.x>width-1 or uv.y>height_count-1:return 1e6
	var ix:=mini(floori(uv.x),width-2);var iz:=mini(floori(uv.y),height_count-2)
	var fx:=uv.x-ix;var fz:=uv.y-iz;var i:=iz*width+ix
	return lerpf(lerpf(values[i],values[i+1],fx),lerpf(values[i+width],values[i+width+1],fx),fz)
func bind(material:ShaderMaterial)->void:
	if texture==null:
		var image:=Image.create_from_data(width,height_count,false,Image.FORMAT_RF,values.to_byte_array())
		texture=ImageTexture.create_from_image(image)
	material.set_shader_parameter("kilauea_basin_heat",true)
	material.set_shader_parameter("kilauea_basin_sdf",texture)
	material.set_shader_parameter("kilauea_basin_grid",Vector4(origin.x,origin.y,width,height_count))
func snapshot()->Dictionary:
	return {"status":status,"authored_not_observed_lava":true,"source_hash":manifest.get("source_float32_sha256",""),"sdf_hash":manifest.get("raw_float32_sha256",""),"threshold_m":manifest.get("authored_threshold_m",0),"area_m2":manifest.get("component_area_estimate_m2",0),"width":width,"height":height_count}
