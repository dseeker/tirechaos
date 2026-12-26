class_name SwissLastLightGrazingEnvironment
extends RefCounted
## Second clean Swiss reference study: actual stronger late-afternoon HDR, physical directional key,
## fixed optical exposure and metric atmospheric extinction. Native opt-in only.
## No scene geometry, physics, tire motion, gameplay camera or progression changes.
const HDR_PATH:="res://assets/skies/qwantani_late_afternoon_puresky_1k.hdr"
const SHADER_PATH:="res://shaders/swiss_last_light_photographic_sky.gdshader"
const SOURCE_AZIMUTH:=216.1389515835 # original RGBE pixel-weighted solar centroid
const SOURCE_ELEVATION:=19.0699205125
const AUTHORED_AZIMUTH:=72.0 # grazing NE art direction against true NW forest road
const SKY_SCALE_NITS:=6500.0 # scene scale, not a calibrated absolute source measurement
const DIRECT_SOURCE_RELATIVE:=7.6869362173
const DIFFUSE_SOURCE_RELATIVE:=1.3323279295
const SUN_LUX:=SKY_SCALE_NITS*DIRECT_SOURCE_RELATIVE
const SUN_TEMPERATURE_K:=4843.0 # source integrated RGB -> McCamy approximation
const FOG_EXTINCTION_M:=0.000105
const APERTURE:=8.0
const SHUTTER:=200.0
const ISO:=100.0
static func allowed()->bool:
	var a:=OS.get_cmdline_user_args()
	return not OS.has_feature("web") and a.has("--swiss-last-light-grazing") and not a.has("--no-swiss-last-light-grazing")
static func direction(azimuth_deg:float=AUTHORED_AZIMUTH)->Vector3:
	var a:=deg_to_rad(azimuth_deg);var e:=deg_to_rad(SOURCE_ELEVATION)
	return Vector3(sin(a)*cos(e),sin(e),-cos(a)*cos(e)).normalized()
static func source_rotation_turns(azimuth_deg:float=AUTHORED_AZIMUTH)->float:
	return (SOURCE_AZIMUTH-azimuth_deg)/360.0
static func source_uv(d:Vector3,azimuth_deg:float=AUTHORED_AZIMUTH)->Vector2:
	d=d.normalized()
	return Vector2(fposmod(atan2(d.x,-d.z)/TAU+source_rotation_turns(azimuth_deg),1.0),acos(clampf(d.y,-1.0,1.0))/PI)
static func apply(en:WorldEnvironment,sun:DirectionalLight3D,exposure:CameraAttributesPhysical,sun_azimuth_deg:float=AUTHORED_AZIMUTH)->bool:
	if OS.has_feature("web") or not bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)):return false
	if en==null or sun==null or exposure==null or not ResourceLoader.exists(HDR_PATH) or not ResourceLoader.exists(SHADER_PATH):return false
	var photo:=load(HDR_PATH) as Texture2D;var source_shader:=load(SHADER_PATH) as Shader
	if photo==null or source_shader==null or photo.get_width()!=1024 or photo.get_height()!=512:return false
	var sky_mat:=ShaderMaterial.new();sky_mat.shader=source_shader
	sky_mat.set_shader_parameter("panorama",photo)
	sky_mat.set_shader_parameter("source_rotation_turns",source_rotation_turns(sun_azimuth_deg))
	sky_mat.set_shader_parameter("source_sun_direction",direction(sun_azimuth_deg))
	sky_mat.set_shader_parameter("disk_adjacent_reference",Vector3(17.3125,14.6875,11.25))
	var sky:=Sky.new();sky.sky_material=sky_mat
	sky.radiance_size=Sky.RADIANCE_SIZE_256;sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	var e:=en.environment
	if e==null:e=Environment.new();en.environment=e
	e.sky=sky;e.sky_rotation=Vector3.ZERO;e.background_mode=Environment.BG_SKY
	e.background_intensity=SKY_SCALE_NITS;e.background_energy_multiplier=1.0
	e.ambient_light_source=Environment.AMBIENT_SOURCE_SKY;e.ambient_light_sky_contribution=1.0;e.ambient_light_energy=1.0
	e.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode=Environment.TONE_MAPPER_AGX;e.tonemap_exposure=1.0
	e.adjustment_enabled=false
	e.fog_enabled=true;e.fog_mode=Environment.FOG_MODE_EXPONENTIAL;e.fog_density=FOG_EXTINCTION_M
	e.fog_light_color=Color("#b0aa9f");e.fog_light_energy=.48;e.fog_aerial_perspective=.45
	e.fog_sky_affect=0.0;e.fog_sun_scatter=.16;e.fog_height_density=0.0
	# Source solar direction and color, deliberately no secondary key/fill lamp.
	sun.basis=Basis.looking_at(-direction(sun_azimuth_deg),Vector3.UP)
	sun.light_intensity_lux=SUN_LUX;sun.light_temperature=SUN_TEMPERATURE_K
	sun.light_color=Color.WHITE;sun.light_energy=1.0;sun.light_angular_distance=.53
	sun.shadow_enabled=true
	exposure.exposure_aperture=APERTURE;exposure.exposure_shutter_speed=SHUTTER;exposure.exposure_sensitivity=ISO
	exposure.exposure_multiplier=1.0;exposure.auto_exposure_enabled=false
	en.camera_attributes=exposure
	return true

## Dedicated preview camera resource only; never attaches to the gameplay camera.
## Compensate shutter as the aperture changes so focal / DOF comparisons retain EV.
static func capture_lens(base:CameraAttributesPhysical,focus_m:float,focal_mm:float=35.0,aperture:float=8.0)->CameraAttributesPhysical:
	var camera:=base.duplicate() as CameraAttributesPhysical
	camera.frustum_focal_length=clampf(focal_mm,24.0,85.0)
	camera.frustum_focus_distance=maxf(.15,focus_m)
	camera.frustum_near=.05;camera.frustum_far=18000.0
	camera.exposure_aperture=clampf(aperture,4.0,16.0)
	camera.exposure_shutter_speed=base.exposure_shutter_speed*pow(base.exposure_aperture/camera.exposure_aperture,2.0)
	return camera
static func metadata(azimuth_deg:float=AUTHORED_AZIMUTH)->Dictionary:
	return {"source":"Qwantani Late Afternoon (Pure Sky) / Poly Haven CC0","source_azimuth_deg":SOURCE_AZIMUTH,"source_elevation_deg":SOURCE_ELEVATION,"authored_azimuth_deg":azimuth_deg,"source_uv":source_uv(direction(azimuth_deg),azimuth_deg),"sky_scene_scale_nits":SKY_SCALE_NITS,"directional_lux":SUN_LUX,"source_direct_to_diffuse_ratio":DIRECT_SOURCE_RELATIVE/DIFFUSE_SOURCE_RELATIVE,"temperature_k_approx":SUN_TEMPERATURE_K,"fog_extinction_per_m":FOG_EXTINCTION_M,"aperture":APERTURE,"shutter_reciprocal_s":SHUTTER,"iso":ISO,"ev100":log(APERTURE*APERTURE*SHUTTER)/log(2.0),"production_or_hardware_claim":false}
