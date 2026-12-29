extends RefCounted
## Registered one-tile native visual-only normal source. Original macro
## mesh, collider, texture paths and surface classification stay intact.
const DATA:="res://assets/elevation/swiss/local_residual/normal_delta.res"
const RAW_SHA:="718bf8616f3d38536575075b187e331a66b71d8fe2d83e21b846d81c11f9b5d3"
const BASELINE:="res://shaders/swiss_geospatial.gdshader"
const ENHANCED:="res://shaders/swiss_geospatial_detail.gdshader"
const BASELINE_RESIDUAL:="res://shaders/swiss_geospatial_local_residual.gdshader"
const ENHANCED_RESIDUAL:="res://shaders/swiss_geospatial_detail_local_residual.gdshader"
static func choice(path:String,requested:bool,survey:bool,compatibility:bool,web:bool,physical:bool,renderer:String,terrain3d:bool,limit:int)->String:
	if not requested or not survey or compatibility or web or not physical or renderer!="forward_plus" or terrain3d:return path
	if path==BASELINE and limit>=12:return BASELINE_RESIDUAL
	if path==ENHANCED and limit>=17:return ENHANCED_RESIDUAL
	return path
static func validated_image()->Image:
	if not ResourceLoader.exists(DATA):return null
	var im:=load(DATA) as Image
	if im==null or im.is_empty() or im.get_size()!=Vector2i(400,400) or im.get_format()!=Image.FORMAT_RGBAH or not im.has_mipmaps() or im.get_mipmap_count()!=8 or im.is_compressed():return null
	var raw:=im.get_data()
	if raw.size()!=1706520:return null
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(raw)
	if h.finish().hex_encode()!=RAW_SHA:return null
	return im
static func install(material:ShaderMaterial,survey:bool,compatibility:bool)->bool:
	if material==null or material.shader==null or not ExperimentalFeatures.runtime_requested(&"swiss_local_residual"):return false
	# Actual hardware limit, never a renderer-name or headless assumption.
	# There is no positive headless path: CPU source/geometry fixtures use
	# explicit pure choice() and original physical material separately.
	var device:=RenderingServer.get_rendering_device()
	if device==null:return false
	var path:=material.shader.resource_path
	var next:=choice(path,true,survey,compatibility,OS.has_feature("web"),bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)),RenderingServer.get_current_rendering_method(),ExperimentalFeatures.runtime_requested(&"terrain3d_swiss"),device.limit_get(RenderingDevice.LIMIT_MAX_TEXTURES_PER_SHADER_STAGE))
	if next==path:return false
	var image:=validated_image()
	if image==null:return false
	var shader:=load(next) as Shader
	if shader==null:return false
	var texture:=ImageTexture.create_from_image(image)
	if texture==null or texture.get_width()!=400 or texture.get_height()!=400:return false
	material.shader=shader
	material.set_shader_parameter("swiss_local_normal_delta",texture)
	return true
