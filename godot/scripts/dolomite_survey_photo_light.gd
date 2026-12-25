class_name DolomiteSurveyPhotoLight
extends RefCounted
## Explicit native-only photo daylight pilot. Reuses existing licensed sky
## data; all terrain heights, colliders, targets and camera positions unchanged.
const SOURCE_PATH:="res://assets/skies/kloofendal_48d_partly_cloudy_puresky.hdr"
const SOURCE_AZIMUTH:=214.189453125 # HDR measured brightest pixel centre
const SOURCE_ELEVATION:=47.900390625
const SCENE_AZIMUTH:=118.0 # authored Schlern lighting, not georeferenced weather
const SUN_LUX:=64000.0
const VISIBLE_AIRLIGHT_STRENGTH:=.38
const SKY_SHADER=preload("res://shaders/dolomite_survey_photo_sky.gdshader")
static func allowed()->bool:
	return not OS.has_feature("web") and "--dolomite-survey-photo-light" in OS.get_cmdline_user_args() and ResourceLoader.exists(SOURCE_PATH)
static func direction()->Vector3:
	var a:=deg_to_rad(SCENE_AZIMUTH);var e:=deg_to_rad(SOURCE_ELEVATION)
	return Vector3(sin(a)*cos(e),sin(e),-cos(a)*cos(e)).normalized()
static func rotation()->float:
	return (SOURCE_AZIMUTH-SCENE_AZIMUTH)/360.0
static func photo_uv(d:Vector3)->Vector2:
	d=d.normalized()
	return Vector2(fposmod(atan2(d.x,-d.z)/TAU+rotation(),1.0),acos(clampf(d.y,-1.0,1.0))/PI)
static func apply(env:Environment,sun:DirectionalLight3D,desktop:bool)->void:
	var sky:=ShaderMaterial.new();sky.shader=SKY_SHADER
	sky.set_shader_parameter("panorama",load(SOURCE_PATH))
	sky.set_shader_parameter("source_rotation",rotation())
	sky.set_shader_parameter("visible_airlight_strength",VISIBLE_AIRLIGHT_STRENGTH)
	env.sky.sky_material=sky
	# Separate direct sun and diffuse HDR radiance. Preserve existing
	# physical camera exposure instead of brightening the whole picture.
	sun.basis=Basis.looking_at(-direction(),Vector3.UP)
	sun.light_intensity_lux=SUN_LUX;sun.light_temperature=5850.0
	sun.light_angular_distance=.75
	env.background_intensity=11000.0 if desktop else 1.0
	env.background_energy_multiplier=1.0 if desktop else .84
	if desktop:
		env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution=1.0;env.ambient_light_energy=.66
	else:
		# Neutral blue-gray hemispheric bounce prevents inaccessible black
		# woodland silhouettes in normalized Compatibility; sky term small
		# to avoid treating the source solar disc as a second directional sun.
		env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color=Color("#bfcbd1")
		env.ambient_light_sky_contribution=.14;env.ambient_light_energy=.34
		sun.light_color=Color("#f4f3ef");sun.light_energy=.78
	# Light distance haze separates the far cliff from the foreground.
	# Still much clearer than fictional regional baseline; no white fog wall.
	env.fog_density=.00011;env.fog_light_color=Color("#a7bbc9")
	env.fog_light_energy=.42 if desktop else .28
	env.fog_aerial_perspective=.22 if desktop else 0.0
	env.fog_sky_affect=.016
