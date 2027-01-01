class_name IrishNaturalFilmLighting
extends RefCounted
## Existing photographed cloud-rich source only. The source HDR provides
## relative spectral/angular evidence; these are artistic radiometric
## calibration settings, not measured geographic lux or camera calibration.
const IBL_BALANCE:=.70
const DIRECT_LUX:=70000.
const DIRECT_K:=5200.
const PRE_TONE_EXPOSURE:=.95
const AGX_CONTRAST:=1.48
const AGX_WHITE:=12.
const HDR_SOURCE:="res://assets/skies/sunflowers_puresky.hdr"
const NEUTRAL_DIRECT_K:=5900.
const NEUTRAL_AGX_CONTRAST:=1.32
const NEUTRAL_AGX_WHITE:=15.
static func apply(env:Environment,sun:DirectionalLight3D,neutral:bool=false)->bool:
	if env==null or sun==null or env.sky==null or not env.sky.sky_material is ShaderMaterial:return false
	if env.ambient_light_source!=Environment.AMBIENT_SOURCE_SKY or env.tonemap_mode!=Environment.TONE_MAPPER_AGX:return false
	var mat:=env.sky.sky_material as ShaderMaterial
	if mat.shader==null or mat.shader.resource_path not in ["res://shaders/irish_regional_sky.gdshader","res://shaders/outdoor_sky.gdshader"]:return false
	var panorama=mat.get_shader_parameter("panorama")
	if not panorama is Texture2D or panorama.resource_path!=HDR_SOURCE:return false
	# Ambient energy is ineffective at sky_contribution=1.0. Adjust
	# only the existing radiance cubemap capture, never the source sky
	# sampled by the visible camera. The direct light remains actual.
	mat.set_shader_parameter("irish_film_ibl_balance",IBL_BALANCE)
	sun.light_intensity_lux=DIRECT_LUX
	sun.light_temperature=NEUTRAL_DIRECT_K if neutral else DIRECT_K
	# A natural film toe/shoulder in the HDR tonemapper, not clipped
	# after-tone contrast, saturation tricks, or an arbitrary LUT.
	env.tonemap_exposure=PRE_TONE_EXPOSURE
	env.tonemap_agx_contrast=NEUTRAL_AGX_CONTRAST if neutral else AGX_CONTRAST
	env.tonemap_agx_white=NEUTRAL_AGX_WHITE if neutral else AGX_WHITE
	# Preserve the existing quality tier's authored enable state. No
	# additional screen-space contact shadow flicker on opaque grass.
	if env.ssao_enabled:
		env.ssao_radius=maxf(env.ssao_radius,1.22)
		env.ssao_intensity=maxf(env.ssao_intensity,1.45)
		env.ssao_power=maxf(env.ssao_power,1.35)
		env.ssao_light_affect=maxf(env.ssao_light_affect,.10)
		env.ssao_ao_channel_affect=maxf(env.ssao_ao_channel_affect,.12)
	return true
