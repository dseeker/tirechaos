class_name IrishDingleCDaylight
extends RefCounted
## Coherent C only. Retain the exact already licensed photographic HDRI;
## retain its measured solar centroid/diameter as a diagnostic only, and
## choose a clear-air visibility design target without changing the sun. This is not a measured Irish weather event.
const ID:=&"irish_actual_dingle_c_daylight_review"
const PANORAMA:="res://assets/skies/sunflowers_puresky.hdr"
const SOURCE_SHA:="430861cb722951c1eeff3b3c5762e7e73a610fcffc4186b5d828c5e7557fe1b4"
const AZIMUTH_DEG:=216.15562779287538
const ELEVATION_DEG:=43.00521992328966
# Solid-angle equivalent diameter of original RGBE rays at >=.5 peak.
const ANGULAR_DIAMETER_DEG:=0.5088845885090724
const STOCK_FOG_DENSITY:=.00062
const CLEAR_FOG_DENSITY:=.00024
const RELATIVE_DIRECT_DIFFUSE_HORIZONTAL:=2.0086545761173653
static func allowed(profile:RegionalTerrainScale)->bool:
	return profile is IrishDingleCoherentTerrain and (profile as IrishDingleCoherentTerrain).actual_dingle_c_active and ExperimentalFeatures.runtime_requested(ID) and ExperimentalFeatures.unavailable_reason(ID).is_empty()
static func direction()->Vector3:
	var az:=deg_to_rad(AZIMUTH_DEG);var el:=deg_to_rad(ELEVATION_DEG)
	return Vector3(sin(az)*cos(el),sin(el),-cos(az)*cos(el)).normalized()
static func source_receipt()->Dictionary:
	# MOR model: T=5% at optical range, if exponential extinction is
	# interpreted in world metres. Godot is not a calibrated visibility meter.
	return {"source":PANORAMA,"source_sha256":SOURCE_SHA,"relative_source_direct_diffuse_horizontal":RELATIVE_DIRECT_DIFFUSE_HORIZONTAL,"source_solar_azimuth_deg":AZIMUTH_DEG,"source_solar_elevation_deg":ELEVATION_DEG,"source_solar_fwhm_equivalent_diameter_deg":ANGULAR_DIAMETER_DEG,"stock_fog_density":STOCK_FOG_DENSITY,"clear_fog_density":CLEAR_FOG_DENSITY,"stock_exponential_mor_model_m":-log(.05)/STOCK_FOG_DENSITY,"clear_exponential_mor_model_m":-log(.05)/CLEAR_FOG_DENSITY,"observed_dingle_weather":false,"absolute_hdr_lux_calibration":false,"fog_only":true,"source_solar_direction_applied":false,"source_solar_diameter_applied":false}
static func apply(profile:RegionalTerrainScale,env:Environment,sun:DirectionalLight3D,exposure:CameraAttributesPhysical)->bool:
	if not allowed(profile) or env==null or sun==null or exposure==null or env.sky==null:return false
	if not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)):return false
	if env.ambient_light_source!=Environment.AMBIENT_SOURCE_SKY or env.tonemap_mode!=Environment.TONE_MAPPER_AGX or not env.fog_enabled:return false
	# Exact stock C weather only, no silent composition with independent
	# atmosphere overrides or an unknown sky rotation/source.
	if env.sky_rotation!=Vector3.ZERO or absf(env.fog_density-STOCK_FOG_DENSITY)>1.e-8:return false
	var sky:=env.sky.sky_material as ShaderMaterial
	if sky==null or sky.shader==null or sky.shader.resource_path not in ["res://shaders/irish_regional_sky.gdshader","res://shaders/outdoor_sky.gdshader"]:return false
	var source:=sky.get_shader_parameter("panorama") as Texture2D
	if source==null or source.resource_path!=PANORAMA or source.get_size()!=Vector2(2048,1024):return false
	# FOG ONLY: the existing actual sun has its own direction, angular
	# diameter, lux and color. The measured photographed solar direction
	# and diameter above are diagnostic; applying either would confound
	# this isolated atmospheric contrast A/B.
	env.fog_density=CLEAR_FOG_DENSITY
	# All direction/angle, lux, temperature, exposure, ambient/sky
	# source/IBL, tonal curve, fog color/energy, volumetrics and shadow
	# quality remain authored.
	return true
