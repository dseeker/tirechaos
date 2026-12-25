class_name IrishMappedLandcoverArt
extends RegionalLandcoverArt
## Exact 2m categorical source raster baked to authored PBR proxies.
func configure(p:RegionalTerrainScale)->void:
	profile=p
	var mapped:=p as IrishMappedTerrain
	lower=IrishMappedTerrain.SOURCE_MIN+Vector2.ONE
	span=Vector2.ONE*2998.0
	image=Image.create_from_data(1500,1500,false,Image.FORMAT_RGBA8,mapped.weight_bytes)
	if not _legacy_material():image.generate_mipmaps()
func weights(loc:Vector2,_h:float,_n:Vector3)->Color:
	var cell:=Vector2i(((loc-IrishMappedTerrain.SOURCE_MIN)/2.0).floor()).clamp(Vector2i.ZERO,Vector2i(1499,1499))
	return image.get_pixel(cell.x,cell.y)
func _shader(web:bool)->Shader:
	if _legacy_material():return super._shader(web)
	return preload("res://shaders/irish_mapped_landcover_compat.gdshader") if web else preload("res://shaders/irish_mapped_landcover.gdshader")
func material(web:bool)->ShaderMaterial:
	var mat:=super.material(web)
	if not _legacy_material():
		mat.set_shader_parameter("mapped_landcover_weights",mat.get_shader_parameter("landcover_weights"))
	return mat

func _legacy_material()->bool:
	return "--mapped-art-legacy" in OS.get_cmdline_user_args() or "--mapped-apron-legacy" in OS.get_cmdline_user_args()
