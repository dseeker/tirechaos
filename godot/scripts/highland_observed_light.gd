class_name HighlandObservedLight
extends RefCounted
## Existing licensed photographed clear-sky HDR source and its measured solar peak.
## Source elevation 43.1 degrees is not altered to counterfeit the Sentinel reference
## (39.37 degrees); this is a coherent alternate clear-day setting, not a reconstruction.
static func apply(world:WorldEnvironment,sun:DirectionalLight3D,camera:CameraAttributesPhysical)->bool:
	if not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)):return false
	var panorama:Texture2D=load("res://assets/skies/kloofendal_43d_clear_puresky.hdr")
	if panorama==null:return false
	var env:=world.environment
	var sky:=ShaderMaterial.new()
	sky.shader=preload("res://shaders/outdoor_sky.gdshader")
	sky.set_shader_parameter("panorama",panorama)
	env.sky.sky_material=sky
	var az:=deg_to_rad(216.)
	var el:=deg_to_rad(43.1)
	var to_sun:=Vector3(sin(az)*cos(el),sin(el),-cos(az)*cos(el))
	sun.basis=Basis.looking_at(-to_sun,Vector3.UP)
	sun.light_intensity_lux=95000.
	sun.light_temperature=6500.
	sun.light_angular_distance=.53
	env.background_intensity=17000.
	env.background_energy_multiplier=1.
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution=1.
	env.ambient_light_energy=.94
	env.tonemap_mode=Environment.TONE_MAPPER_AGX
	env.tonemap_exposure=1.
	env.fog_density=.000115
	env.fog_light_color=Color("#96a6b0")
	env.fog_light_energy=.70
	env.fog_sky_affect=.026
	env.fog_sun_scatter=.045
	env.fog_aerial_perspective=.20
	env.volumetric_fog_density=.000025
	camera.exposure_aperture=8.
	camera.exposure_shutter_speed=400.
	camera.exposure_sensitivity=100.
	camera.auto_exposure_enabled=false
	world.camera_attributes=camera
	if HighlandRegionalPhotoSky.allowed() and not HighlandRegionalPhotoSky.apply(world,sun,camera):push_warning("Verified Highland photo sky unavailable")
	return true
