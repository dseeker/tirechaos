class_name HighlandRegionalPhotoSky
extends RefCounted
## Real photographed 4K HDR, not Scottish weather observation. Original source solar angle preserved.
const PATH:="res://assets/highland_source_scans/sky_hdr.hdr"
const ELEVATION_DEG:=47.8564453125
const AZIMUTH_DEG:=214.2333984375
const DIFFUSE_HORIZONTAL_RAW:=1.5499966882474436
const DIRECT_NORMAL_RAW:=4.362589757330597
const SKY_NITS_SCALE:=16000.
static func allowed()->bool:
	return not OS.has_feature("web") and "--highland-regional-photo-sky" in OS.get_cmdline_user_args()
static func apply(world:WorldEnvironment,sun:DirectionalLight3D,camera:CameraAttributesPhysical)->bool:
	if not allowed() or not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)):return false
	if not FileAccess.file_exists(PATH) or FileAccess.get_sha256(PATH)!="3061c00a16ecae748e84fd6c44c04804f539c118bb66325db858bad87b11bf88":return false
	var img:=Image.load_from_file(PATH)
	if img==null or img.get_size()!=Vector2i(4096,2048):return false
	var panorama:=ImageTexture.create_from_image(img)
	var sky:=ShaderMaterial.new();sky.shader=preload("res://shaders/outdoor_sky.gdshader");sky.set_shader_parameter("panorama",panorama)
	var env:=world.environment;env.sky.sky_material=sky
	var az:=deg_to_rad(AZIMUTH_DEG);var el:=deg_to_rad(ELEVATION_DEG)
	var to_sun:=Vector3(sin(az)*cos(el),sin(el),-cos(az)*cos(el))
	sun.basis=Basis.looking_at(-to_sun,Vector3.UP)
	sun.light_intensity_lux=DIRECT_NORMAL_RAW*SKY_NITS_SCALE
	# Peak radiometric warm-neutral RGB measured at disk. Source CCT near daylight D65.
	sun.light_temperature=6500.;sun.light_angular_distance=.53
	env.background_intensity=SKY_NITS_SCALE;env.background_energy_multiplier=1.
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY;env.ambient_light_sky_contribution=1.;env.ambient_light_energy=1.
	# Preserve baseline camera exposure and existing atmospheric extinction for attributable A/B.
	world.camera_attributes=camera
	return true
