class_name IrishMappedLandcoverArt
extends RegionalLandcoverArt
## Exact 2m categorical source raster baked to authored PBR proxies.
func configure(p:RegionalTerrainScale)->void:
	profile=p
	var mapped:=p as IrishMappedTerrain
	lower=IrishMappedTerrain.SOURCE_MIN+Vector2.ONE
	span=Vector2.ONE*2998.0
	image=Image.create_from_data(1500,1500,false,Image.FORMAT_RGBA8,mapped.weight_bytes)
	if not _legacy_material() and not _padded_fallback():image.generate_mipmaps()
func weights(loc:Vector2,_h:float,_n:Vector3)->Color:
	var cell:=Vector2i(((loc-IrishMappedTerrain.SOURCE_MIN)/2.0).floor()).clamp(Vector2i.ZERO,Vector2i(1499,1499))
	return image.get_pixel(cell.x,cell.y)
func _shader(web:bool)->Shader:
	if _legacy_material() or _padded_fallback():return super._shader(web)
	var mapped:=profile as IrishMappedTerrain
	if not web and mapped!=null and mapped.outer_preview!=null and mapped.outer_preview.color_ready:
		return preload("res://shaders/irish_mapped_measured_outer.gdshader")
	return preload("res://shaders/irish_mapped_landcover_compat.gdshader") if web else preload("res://shaders/irish_mapped_landcover.gdshader")
func material(web:bool)->ShaderMaterial:
	var mat:=super.material(web)
	if _padded_fallback():
		var padded:=padded_weights()
		mat.set_shader_parameter("landcover_weights",ImageTexture.create_from_image(padded))
		mat.set_shader_parameter("landcover_min",lower-Vector2.ONE*128.0)
		mat.set_shader_parameter("landcover_span",Vector2(padded.get_size()-Vector2i.ONE)*2.0)
		mat.set_shader_parameter("landcover_size",Vector2(padded.get_size()))
	elif not _legacy_material():
		mat.set_shader_parameter("mapped_landcover_weights",mat.get_shader_parameter("landcover_weights"))
		if mat.shader.resource_path=="res://shaders/irish_mapped_measured_outer.gdshader":
			var mapped:=profile as IrishMappedTerrain
			mapped.outer_preview.bind_color(mat)
	return mat

func _legacy_material()->bool:
	return "--mapped-art-legacy" in OS.get_cmdline_user_args() or "--mapped-apron-legacy" in OS.get_cmdline_user_args()
func _padded_fallback()->bool:
	return "--mapped-apron-baked-fallback" in OS.get_cmdline_user_args() and not _legacy_material()
func padded_weights()->Image:
	# Use the actual proven legacy shader path, but never clamp a narrow
	# class pixel to the horizon. Preserve every 2m source texel exactly;
	# authored visual-only transition lives only beyond the source extent.
	const BORDER:=64
	const SOURCE:=1500
	const FULL:=SOURCE+BORDER*2
	const SCENIC:=Color(.62,.27,.09,.02)
	var padded:=Image.create(FULL,FULL,false,Image.FORMAT_RGBA8)
	padded.fill(SCENIC)
	padded.blit_rect(image,Rect2i(0,0,SOURCE,SOURCE),Vector2i(BORDER,BORDER))
	for y in FULL:
		if y<BORDER or y>=BORDER+SOURCE:
			for x in FULL:_padded_pixel(padded,x,y,SCENIC)
		else:
			for x in BORDER:
				_padded_pixel(padded,x,y,SCENIC)
				_padded_pixel(padded,x+BORDER+SOURCE,y,SCENIC)
	return padded
func _padded_pixel(padded:Image,x:int,y:int,scenic:Color)->void:
	var q:=Vector2i(x-64,y-64)
	var clamped:=q.clamp(Vector2i.ZERO,Vector2i(1499,1499))
	var distance_m:=Vector2(q-clamped).length()*2.0
	if distance_m>=95.0:return
	var w:=image.get_pixel(clamped.x,clamped.y)
	padded.set_pixel(x,y,w.lerp(scenic,smoothstep(8.0,95.0,distance_m)))
