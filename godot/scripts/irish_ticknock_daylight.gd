class_name IrishTicknockDaylight
extends RefCounted
## CC0 Ticknock04 photographed 53.246948,-6.236076, exact source upper
## sky rays preserved where known clear; source terrain excluded.
## Relative HDR measurement is not absolute camera lux calibration.
const ID=&"irish_ticknock_daylight_review"
const PANORAMA="res://assets/skies/ticknock_04_directional_sky_v3.hdr"
const SOURCE_SHA="f20782cb9ad62b17aa2238290c4e28622d3cb1a03d3f48884443ca34b4477943"
const DERIVED_SHA="1643f9210f82c5910dcab0de7f3f4a066995736f21c54c4657e216e87fad79e1"
const AZIMUTH_DEG:=232.61561260992204
const ELEVATION_DEG:=39.49671699736002
const DIRECT_LUX:=5500.
const DIRECT_K:=8500.
const ANGULAR_DIAMETER_DEG:=18.
const IBL_BALANCE:=.62
const DIFFUSE_CEILING:=2.8
static func enabled()->bool:
	if not ExperimentalFeatures.runtime_requested(ID) or not ExperimentalFeatures.unavailable_reason(ID).is_empty():return false
	if not ResourceLoader.exists(PANORAMA):return false
	var t:=load(PANORAMA) as Texture2D
	return t!=null and Vector2i(t.get_width(),t.get_height())==Vector2i(2048,1024)
static func material(t:Texture2D)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/irish_ticknock_sky.gdshader")
	mat.set_shader_parameter("panorama",t)
	mat.set_shader_parameter("diffuse_ceiling",DIFFUSE_CEILING)
	mat.set_shader_parameter("ibl_balance",IBL_BALANCE)
	return mat
static func direction()->Vector3:
	var az:=deg_to_rad(AZIMUTH_DEG);var el:=deg_to_rad(ELEVATION_DEG)
	return Vector3(sin(az)*cos(el),sin(el),-cos(az)*cos(el))
static func apply_light(env:Environment,sun:DirectionalLight3D)->void:
	# Actual source has no hard solar disk: broad retained cloud opening
	# is ~0.167 horizontal radiance of remaining sky in a 20deg cone.
	# Keep authored shadow and quality enable states, not hard sunlight.
	sun.light_intensity_lux=DIRECT_LUX
	sun.light_temperature=DIRECT_K
	sun.light_angular_distance=ANGULAR_DIAMETER_DEG
	# Source radiance stays physically cool. No arbitrary tone/exposure
	# change, new artificial warmth or LUT.
	env.fog_sun_scatter=0.
