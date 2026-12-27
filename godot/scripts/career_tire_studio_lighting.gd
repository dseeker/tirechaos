extends RefCounted
## Photographed CC0 indoor octabox environment; separate product studio only.
## Relative HDR source radiance is preserved, absolute nits are an artistic
## exposure choice, not a measured on-site studio calibration.
const HDR_PATH="res://assets/career_tires/source_art/studio_small_09_1k.hdr"
static func enabled()->bool:
	var args:=OS.get_cmdline_user_args()
	return not "--tire-source-art-baseline" in args and not "--tire-source-art-v1" in args and not "--tire-source-studio-old-light" in args
static func apply(env:Environment,world:WorldEnvironment,physical:bool)->void:
	var pano:=PanoramaSkyMaterial.new()
	pano.panorama=load(HDR_PATH)
	pano.energy_multiplier=1.
	var sky:=Sky.new()
	sky.sky_material=pano
	sky.radiance_size=Sky.RADIANCE_SIZE_256
	sky.process_mode=Sky.PROCESS_MODE_QUALITY
	env.sky=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution=1.
	env.ambient_light_energy=.82 if physical else .72
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.background_intensity=2200. if physical else 1.
	if physical:
		var exposure:=CameraAttributesPhysical.new()
		exposure.exposure_aperture=8.
		# Actual bracket: V3 median display luminance 21–25 was too dark;
		# V4 +1.74 EV gave 91–100 and washed carbon black to clay gray.
		# Midpoint +0.81 EV: 125/100 * 280/200 = 1.75. Preserve HDR/lamps.
		# No post-render corrections and no change to gameplay camera.
		var args:=OS.get_cmdline_user_args()
		var v2:= "--tire-source-studio-v2-light" in args
		var v4:= "--tire-source-studio-v4-light" in args
		exposure.exposure_shutter_speed=125. if v2 else (60. if v4 else 100.)
		exposure.exposure_sensitivity=200. if v2 else (320. if v4 else 280.)
		world.camera_attributes=exposure
static func lamps()->Array:
	# Softbox reflections are carried by the actual HDR; these are restrained
	# neutral fill points, not bright outdoor sun in a product studio.
	return [[Vector3(-36,-44,0),Color("#fbf8f2"),.85,3500.0],[Vector3(-22,138,0),Color("#eaf2ff"),.55,2200.0],[Vector3(-54,70,0),Color("#faffff"),.36,1400.0]]
