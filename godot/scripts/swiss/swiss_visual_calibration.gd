class_name SwissVisualCalibration
extends RefCounted
## Stage-local visual-only exposure and alpine depth. Use the actual source
## HDR sky, true survey dimensions, distinct physical/normalized light paths.
static func apply(en:WorldEnvironment,sun:DirectionalLight3D,camera:CameraAttributesPhysical,compatibility:bool,physical_units:bool)->void:
	var env:=en.environment
	camera.exposure_aperture=8.0
	# Isolated opt-in camera exposure bracket: +1 stop at fixed aperture and ISO.
	# No gamma, ambient, sun, fog, material or gameplay changes.
	var exposure_candidate:=physical_units and not compatibility and DesktopVisualQuality.surveyed_enabled() and "--swiss-daylight-exposure" in OS.get_cmdline_user_args()
	camera.exposure_shutter_speed=320.0 if exposure_candidate else 640.0
	en.set_meta("swiss_daylight_exposure_candidate",exposure_candidate)
	camera.exposure_sensitivity=100.0
	camera.auto_exposure_enabled=false
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC if compatibility else Environment.TONE_MAPPER_AGX
	env.tonemap_exposure=1.0
	env.fog_enabled=true;env.fog_mode=Environment.FOG_MODE_EXPONENTIAL
	env.fog_density=.000115
	env.fog_light_color=Color("#96a6b0") if not compatibility else Color("#677b8e")
	env.fog_light_energy=.70 if not compatibility else .48
	env.fog_sky_affect=.026;env.fog_sun_scatter=.045 if not compatibility else 0.0
	env.fog_aerial_perspective=.20 if not compatibility else 0.0
	sun.light_color=Color("#f5f2e9");sun.light_temperature=6500
	sun.light_angular_distance=.53
	if physical_units:
		en.camera_attributes=camera
		env.background_intensity=13000.0;env.background_energy_multiplier=.86
		env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution=1.0;env.ambient_light_energy=.88
		sun.light_intensity_lux=82500.0;sun.light_energy=1.0
	else:
		en.camera_attributes=null if compatibility else camera
		env.background_intensity=1.0;env.background_energy_multiplier=.87
		env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color=Color("#b2bfcc")
		env.ambient_light_sky_contribution=0.0;env.ambient_light_energy=.37
		sun.light_intensity_lux=1.0;sun.light_energy=1.07
