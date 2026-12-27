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
		exposure.exposure_shutter_speed=125.
		exposure.exposure_sensitivity=200.
		world.camera_attributes=exposure
static func lamps()->Array:
	# Softbox reflections are carried by the actual HDR; these are restrained
	# neutral fill points, not bright outdoor sun in a product studio.
	return [[Vector3(-36,-44,0),Color("#fbf8f2"),.85,3500.0],[Vector3(-22,138,0),Color("#eaf2ff"),.55,2200.0],[Vector3(-54,70,0),Color("#faffff"),.36,1400.0]]
