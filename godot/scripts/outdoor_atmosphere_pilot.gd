class_name OutdoorAtmospherePilot
extends Node
## Opt-in desktop-only lighting experiment. No physical world changes. Named
## source HDRI remains static at its measured sun; moving-sun/cloud mode uses
## an original analytic sky instead to avoid a second photographed sun.
const SKY_SHADER=preload("res://shaders/atmosphere_pilot.gdshader")
const RAYLEIGH_SCALE_M:=8000.0
const AEROSOL_SCALE_M:=1200.0
const CLOUD_BASE_M:=1400.0
const CLOUD_TOP_M:=2900.0
const FLAG:="--atmosphere-pilot"
var environment:Environment
var sun:DirectionalLight3D
var sky_material:ShaderMaterial
var source_sky:Material
var source_intensity:=15000.0
var source_lux:=95000.0
var source_fog:=0.00055
var source_temp:=6500.0
var source_direction:=Vector3.UP
var source_altitude:=0.0
var altitude_datum:=0.0
var true_altitude:=false
var analytic:=false
var cloud_cover:=0.0
var solar_elevation_override:float=-1.0
var solar_speed_deg_s:=0.0
var visual_clock:=0.0
var last_altitude:float=-INF
var last_angle:float=-INF
var last_cloud_step:float=-INF
var reference:Dictionary={}
var latest:Dictionary={}
var compute_backend:RefCounted
var compute_material:ShaderMaterial
var compute_active:=false
var environment_profile:=""

static func allowed(requested:bool,renderer:String,web:bool,physical:bool)->bool:
	return requested and renderer=="forward_plus" and not web and physical
static func profile_mode(owner:Node=null)->int:
	if is_instance_valid(owner):
		var settings:=owner.get_node_or_null("/root/PlayerSettings")
		if is_instance_valid(settings):return int(settings.values.get("outdoor_atmosphere",0))
	return 0
static func requested(owner:Node=null)->bool:return FLAG in OS.get_cmdline_user_args() or profile_mode(owner)>0
static func active(owner:Node=null)->bool:
	return allowed(requested(owner),"forward_plus" if DisplayServer.get_name()=="headless" else RenderingServer.get_current_rendering_method(),OS.has_feature("web"),bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)))

static func air_mass(elevation_deg:float)->float:
	# Kasten & Young 1989, relative optical path in the visible atmosphere.
	var e:=clampf(elevation_deg,.5,90.0)
	return 1.0/(sin(deg_to_rad(e))+.50572*pow(e+6.07995,-1.6364))
static func density(altitude_m:float,scale_m:float)->float:
	return exp(-maxf(0.0,altitude_m)/scale_m)
static func physical_state(altitude_m:float,elevation_deg:float,cover:float)->Dictionary:
	var h:=clampf(altitude_m,0.0,11000.0)
	var a:=air_mass(elevation_deg)
	var molecules:=density(h,RAYLEIGH_SCALE_M)
	var aerosols:=density(h,AEROSOL_SCALE_M)
	# Broadband visible optical depths, representative clear air. Not measured
	# weather and not full multiple-scattering or spectral colour calibration.
	var direct:=exp(-a*(.10*molecules+.09*aerosols))
	var effective_cover:=clampf(cover,0.0,.95) if h<CLOUD_TOP_M else 0.0
	var cloud_direct:=lerpf(1.0,.38,effective_cover)
	var ext:=.000035*molecules+.00065*aerosols
	return {"altitude_m":h,"elevation_deg":elevation_deg,"air_mass":a,"molecular_density":molecules,"aerosol_density":aerosols,"direct_transmittance":direct*cloud_direct,"extinction_per_m":ext,"visibility_m":3.912/maxf(ext,.000001),"effective_cover":effective_cover}
static func direction(azimuth:float,elevation:float)->Vector3:
	var e:=deg_to_rad(elevation)
	return Vector3(sin(azimuth)*cos(e),sin(e),-cos(azimuth)*cos(e)).normalized()

func configure(env:Environment,directional:DirectionalLight3D,panorama:Texture2D,base_height:float,datum:float,geographic:bool,force_analytic:=false,cover:=0.0,profile:="")->void:
	environment=env;sun=directional;environment_profile=profile
	source_sky=environment.sky.sky_material
	source_intensity=environment.background_intensity;source_lux=sun.light_intensity_lux
	source_fog=environment.fog_density;source_temp=sun.light_temperature
	source_direction=sun.global_basis.z.normalized()
	source_altitude=base_height;altitude_datum=datum;true_altitude=geographic
	analytic=force_analytic or profile_mode(self)==2;cloud_cover=clampf(.48 if profile_mode(self)==2 else cover,0.0,.9)
	for arg in OS.get_cmdline_user_args():
		if arg=="--atmosphere-pilot-clouds":analytic=true;cloud_cover=.48
		elif arg.begins_with("--atmosphere-pilot-elevation="):
			analytic=true;solar_elevation_override=clampf(float(arg.get_slice("=",1)),6.0,75.0)
		elif arg.begins_with("--atmosphere-pilot-day-speed="):
			analytic=true;solar_speed_deg_s=clampf(float(arg.get_slice("=",1)),-.05,.05)
		elif arg.begins_with("--atmosphere-pilot-cloud-cover="):
			analytic=true;cloud_cover=clampf(float(arg.get_slice("=",1)),0.0,.9)
	var original_e:=rad_to_deg(asin(source_direction.y))
	reference=physical_state(base_height,original_e,0.0)
	sky_material=ShaderMaterial.new();sky_material.shader=SKY_SHADER
	sky_material.set_shader_parameter("panorama",panorama)
	sky_material.set_shader_parameter("analytic_sky",analytic)
	sky_material.set_shader_parameter("neutral_lower_photo",profile=="volcanic" and source_sky is ShaderMaterial and source_sky.shader.resource_path=="res://shaders/irish_regional_sky.gdshader")
	sky_material.set_shader_parameter("cloud_cover",cloud_cover)
	environment.sky.sky_material=sky_material
	environment.sky.radiance_size=Sky.RADIANCE_SIZE_128
	environment.sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	environment.fog_aerial_perspective=.38
	# The photo/analytic background supplies aerial colour; avoid another
	# white fog over the entire near-field and high-albedo snow.
	environment.fog_sky_affect=.025
	environment.fog_sun_scatter=.06
	set_view(base_height,original_e if solar_elevation_override<0 else solar_elevation_override,0.0,true)
	# The upstream cloud hemisphere is calibrated from a lowland observer.
	# Keep geographic altitude-dependent sky in our original bounded pass.
	# Do not initialize compute resources at all in Web/Compatibility/headless.
	# The non-threaded WebGL template omits RenderingDevice API entirely;
	# even a dead static reference would fail GDScript compilation there.
	if analytic and cloud_cover>.001 and (not geographic or environment_profile=="volcanic") and DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="forward_plus" and RenderingServer.has_method("get_rendering_device") and RenderingServer.call("get_rendering_device")!=null and "--atmosphere-pilot-analytic-only" not in OS.get_cmdline_user_args():
		compute_backend=load("res://addons/clayjohn_clouds/compute_cloud_backend.gd").new()
		compute_material=ShaderMaterial.new()
		compute_material.shader=load("res://addons/clayjohn_clouds/compute_cloud_display.gdshader")
		compute_backend.start()

func set_view(altitude:float,elevation:float,cloud_phase:float,force:=false)->void:
	# Quantized updates intentionally avoid triggering cubemap refresh on
	# every camera movement; the visible cloud pass has no global TIME.
	var h:=clampf(roundf(altitude/200.0)*200.0,0.0,11000.0)
	var e:=clampf(roundf(elevation*2.0)*.5,6.0,75.0) if analytic else elevation
	var phase:=floorf(cloud_phase/20.0)*20.0 if analytic and cloud_cover>.001 else 0.0
	if not force and h==last_altitude and e==last_angle and phase==last_cloud_step:return
	last_altitude=h;last_angle=e;last_cloud_step=phase
	latest=physical_state(h,e,cloud_cover)
	var azimuth:=atan2(source_direction.x,-source_direction.z)
	var to_sun:=direction(azimuth,e) if analytic else source_direction
	# Preserve calibrated measured original sky/sun energies at reference.
	# Alter only physically motivated optical-transmission ratios and keep
	# upper bounds appropriate to daylight. Camera's original EV is retained.
	var ratio:float=latest.direct_transmittance/reference.direct_transmittance
	sun.global_basis=Basis.looking_at(-to_sun,Vector3.UP)
	sun.light_intensity_lux=clampf(source_lux*ratio,8000.0,112000.0)
	# Approximate warmer broad spectral response at long optical paths;
	# photographic HDRI mode retains its original measured white balance.
	sun.light_temperature=clampf(source_temp-1000.0*maxf(0.0,float(latest.air_mass)-float(reference.air_mass))*.32,4050.0,7200.0) if analytic else source_temp
	var sky_ratio:=clampf(.42+.58*float(latest.molecular_density)/maxf(float(reference.molecular_density),.01),.65,1.25)
	environment.background_intensity=source_intensity*sky_ratio
	if environment_profile!="volcanic":
		environment.fog_density=clampf(float(latest.extinction_per_m),.000018,.00065)
		# A lower quality tier can suspend the volumetric render pass, but
		# preserve the current authored altitude state for live restoration.
		if environment.volumetric_fog_enabled or bool(environment.get_meta(DesktopVisualQuality.OUTDOOR_DYNAMIC_VOLUME_META,false)):
			environment.volumetric_fog_density=minf(.00012,environment.fog_density*.22)
		# A desaturated aerial perspective, rather than blanket white haze.
		environment.fog_light_color=Color("#aebfce").lerp(Color("#9bb8d1"),clampf(h/8500.0,0.0,1.0))
	# Caldera's authored local aerosol layer and plume field remain the
	# actual source of fog extinction; do not overwrite with clear air.
	sky_material.set_shader_parameter("sun_direction",to_sun)
	sky_material.set_shader_parameter("sun_tint",Vector3(1.0,clampf(sun.light_temperature/6500.0,.62,1.0),clampf(sun.light_temperature/6500.0,.45,1.0)))
	sky_material.set_shader_parameter("observer_altitude",h)
	sky_material.set_shader_parameter("sky_molecular",float(latest.molecular_density))
	sky_material.set_shader_parameter("sky_aerosol",float(latest.aerosol_density))
	sky_material.set_shader_parameter("cloud_phase",phase)
	latest["sun_lux"]=sun.light_intensity_lux;latest["background_nits"]=environment.background_intensity
	latest["fog_density"]=environment.fog_density;latest["sun_direction"]=to_sun;latest["analytic"]=analytic

func _process(delta:float)->void:
	if not is_instance_valid(environment) or not is_instance_valid(sun):return
	visual_clock+=delta/maxf(Engine.time_scale,.01)
	var cam:=get_viewport().get_camera_3d()
	var altitude:=source_altitude
	if true_altitude and is_instance_valid(cam):altitude=cam.global_position.y+altitude_datum
	var angle:=rad_to_deg(asin(source_direction.y)) if solar_elevation_override<0 else solar_elevation_override
	set_view(altitude,angle+visual_clock*solar_speed_deg_s,visual_clock)
	if compute_backend!=null and not compute_backend.failed:
		var to_sun:Vector3=latest.sun_direction
		var tint:=Vector3(1.0,clampf(sun.light_temperature/6500.0,.62,1.0),clampf(sun.light_temperature/6500.0,.45,1.0))
		compute_backend.update(to_sun,sun.light_intensity_lux,tint,cloud_cover,visual_clock)
		if compute_backend.complete_images>0:
			compute_backend.apply(compute_material)
			compute_material.set_shader_parameter("pilot_sun_direction",to_sun)
			if not compute_active:
				compute_active=true
				environment.sky.sky_material=compute_material
				environment.sky.radiance_size=Sky.RADIANCE_SIZE_256
				environment.sky.process_mode=Sky.PROCESS_MODE_REALTIME

func _exit_tree()->void:
	if compute_backend!=null:
		if is_instance_valid(environment) and is_instance_valid(environment.sky) and environment.sky.sky_material==compute_material:
			environment.sky.sky_material=sky_material
		compute_backend.stop()
		compute_backend=null
