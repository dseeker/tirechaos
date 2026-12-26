class_name EverestVisualCalibration
extends RefCounted
## Stage-local, manual daylight exposure. Godot physical light units require
## a WorldEnvironment camera exposure even with Compatibility rendering.
## The web export disables physical units; keep that separate from desktop GL.
static func apply(en:WorldEnvironment,sun:DirectionalLight3D,camera:CameraAttributesPhysical,compatibility:bool,physical_units:bool)->void:
	var env:=en.environment
	# Clear high-alpine daylight with snow exposure headroom. The lens
	# director can copy this calibration without changing its world source.
	camera.exposure_aperture=8.0
	camera.exposure_shutter_speed=800.0
	camera.exposure_sensitivity=100.0
	camera.auto_exposure_enabled=false
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC if compatibility else Environment.TONE_MAPPER_AGX
	env.tonemap_exposure=1.0
	env.fog_enabled=true
	env.fog_light_color=Color("#aec6db")
	env.fog_density=.000075
	env.fog_sky_affect=.10
	env.fog_sun_scatter=.12
	sun.light_color=Color("#fff4e8")
	sun.light_temperature=6500
	sun.light_angular_distance=.53
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=420.0
	if compatibility:
		env.ssao_enabled=false
		env.ssil_enabled=false
		env.ssr_enabled=false
		env.sdfgi_enabled=false
		env.volumetric_fog_enabled=false
		env.glow_enabled=false
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance=150.0
		sun.directional_shadow_fade_start=.76
		sun.shadow_contact_shadows_allow=false
		WebStableGroundShadows.install(sun)
	if physical_units:
		# Native GL may still have the desktop physical-unit project setting.
		# Do not leave a 90,000-lux sun exposed through a null camera resource.
		en.camera_attributes=camera
		env.background_intensity=18000.0 if compatibility else 12500.0
		env.background_energy_multiplier=.92 if compatibility else .84
		env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution=1.0
		env.ambient_light_energy=1.0
		sun.light_intensity_lux=90000.0
		sun.light_energy=1.0
	else:
		# Web/nonphysical path: bounded scene-linear light and normalized sky.
		en.camera_attributes=null if compatibility else camera
		env.background_intensity=1.0
		env.background_energy_multiplier=.82
		env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color=Color("#bdd3ed")
		env.ambient_light_sky_contribution=0.0
		env.ambient_light_energy=.42
		sun.light_intensity_lux=1.0
		sun.light_energy=1.16
	if compatibility or not physical_units:
		var gradient:=ProceduralSkyMaterial.new()
		gradient.sky_top_color=Color("#416f9f")
		gradient.sky_horizon_color=Color("#c1d9ed")
		gradient.ground_horizon_color=gradient.sky_horizon_color
		gradient.sky_curve=.18
		gradient.ground_curve=.18
		gradient.ground_bottom_color=Color("#4b6079")
		gradient.sun_angle_max=8.0
		gradient.sun_curve=.16
		env.sky.sky_material=gradient
