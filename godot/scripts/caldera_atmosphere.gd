class_name CalderaAtmosphere
extends Node3D
## Daylight volcanic atmosphere on the authored metre-scale landscape.
## Real HDRI reference, altitude proxy and haze. No simulation of actual
## volcano eruption, no collision, score, force or gameplay clock changes.
const SUN_AZIMUTH:=214.1
const SUN_ELEVATION:=48.0
const SOURCE_SKY:="res://assets/skies/kloofendal_48d_partly_cloudy_puresky.hdr"
const SUN_LUX:=58000.0
const CLEAR_SKY:="res://assets/skies/kloofendal_43d_clear_puresky.hdr"
const CLEAR_SUN_AZIMUTH:=216.165
const CLEAR_SUN_ELEVATION:=42.929
const CLEAR_SUN_LUX:=79000.0
const SKY_NITS:=12500.0
const DATUM_PROXY:=350.0 # fictional landscape, not surveyed absolute elevation
const PLUME_SHADER=preload("res://shaders/caldera_atmosphere_plume.gdshader")
var terrain:Node3D
var environment:Environment
var sunlight:DirectionalLight3D
var camera_units:CameraAttributesPhysical
var desktop:=false
var detailed:=false
var has_region:=false
var visual:=false
var plume_batch:MultiMeshInstance3D
var plume_material:ShaderMaterial
var vents:Array[Dictionary]=[]
var fog_nodes:Array[FogVolume]=[]
var clock:=0.0
var update_accum:=0.0
var last_altitude:=-INF
var latest:Dictionary={}
var style:=0

static func allowed()->bool:return "--baseline-caldera-atmosphere" not in OS.get_cmdline_user_args()
static func density_at(altitude_m:float,region:bool)->float:
	# Representative aerosol optical depth, not measured volcanic gas concentration.
	# Exponential haze stays denser in lower valleys while near tire stays clear.
	var a:=maxf(0.0,altitude_m)
	return (.00025+.00058*exp(-a/1550.0)) if region else (.00080+.00078*exp(-a/720.0))
static func transmission(d:float,extinction:float)->float:return exp(-maxf(0.0,d)*maxf(0.0,extinction))
static func sun_direction()->Vector3:return OutdoorAtmospherePilot.direction(deg_to_rad(SUN_AZIMUTH),SUN_ELEVATION)

func configure(w:Node3D,env:Environment,sun:DirectionalLight3D,exposure:CameraAttributesPhysical,quality:bool)->void:
	terrain=w;environment=env;sunlight=sun;camera_units=exposure;detailed=quality
	has_region=w.regional_profile is CalderaRegion
	visual=DisplayServer.get_name()!="headless"
	desktop=not WebProfile.compatibility() and (not visual or RenderingServer.get_current_rendering_method()=="forward_plus") and bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false))
	style=OutdoorAtmospherePilot.profile_mode(self)
	var photo:Texture2D=load(selected_sky_path())
	if desktop:
		var mat:=ShaderMaterial.new();mat.shader=preload("res://shaders/outdoor_sky.gdshader");mat.set_shader_parameter("panorama",photo);environment.sky.sky_material=mat
		environment.background_intensity=SKY_NITS;environment.background_energy_multiplier=1.0
		environment.ambient_light_source=Environment.AMBIENT_SOURCE_SKY;environment.ambient_light_sky_contribution=1.0;environment.ambient_light_energy=.90
		environment.tonemap_mode=Environment.TONE_MAPPER_AGX;environment.tonemap_exposure=1.0
		if is_instance_valid(camera_units):
			camera_units.exposure_aperture=8.0;camera_units.exposure_shutter_speed=320.0;camera_units.exposure_sensitivity=125.0
	else:
		# Safe actual Compatibility sky path: full photographic panorama,
		# no half-resolution sky subpass, no RenderingDevice/FogVolumes.
		var pano:=PanoramaSkyMaterial.new();pano.panorama=photo;environment.sky.sky_material=pano
		environment.background_intensity=1.0;environment.background_energy_multiplier=.86
		environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;environment.ambient_light_color=Color("#bdc9d1");environment.ambient_light_energy=.43;environment.ambient_light_sky_contribution=.12
		environment.tonemap_mode=Environment.TONE_MAPPER_FILMIC;environment.tonemap_exposure=1.0
		sunlight.light_color=Color("#f4f2e9");sunlight.light_energy=1.05
		if bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)):
			# Desktop Compatibility with physical units is not normalized Web.
			# Retain a physically exposed camera and HDR sky luminance.
			environment.background_intensity=SKY_NITS
			environment.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
			environment.ambient_light_sky_contribution=1.0;environment.ambient_light_energy=.90
			if is_instance_valid(camera_units):
				camera_units.exposure_aperture=8.0;camera_units.exposure_shutter_speed=500.0;camera_units.exposure_sensitivity=100.0
				camera_units.auto_exposure_enabled=false
	if CalderaLithofacies.active(w.regional_profile):
		var corrected:=ShaderMaterial.new()
		corrected.shader=preload("res://shaders/irish_regional_sky.gdshader")
		corrected.set_shader_parameter("panorama",photo)
		corrected.set_shader_parameter("horizon_radiance",Vector3(.407,.442,.535))
		corrected.set_shader_parameter("lower_radiance",Vector3(.145,.160,.215))
		environment.sky.sky_material=corrected
	# Actual measured sun peak of source photo rather than arbitrary red light.
	sunlight.global_basis=Basis.looking_at(-selected_sun_direction(),Vector3.UP)
	sunlight.light_intensity_lux=CLEAR_SUN_LUX if clear_day() else SUN_LUX;sunlight.light_temperature=6250.0 if clear_day() else 6050.0
	sunlight.light_angular_distance=.53 if clear_day() else 1.35 # clear solar disk vs softened haze
	sunlight.shadow_enabled=true
	terrain.sky_sun_direction=selected_sun_direction()
	environment.fog_mode=Environment.FOG_MODE_EXPONENTIAL;environment.fog_enabled=true
	# Compatibility treats display-referred fog more brightly; match its
	# real photographed horizon RGB rather than bleaching distant basalt.
	# Actual same-camera native GL calibration: far RGB 215/218/216 ->
	# 120/127/137 with visible terrain and preserved distance extinction.
	environment.fog_light_color=Color("#a4aaaf") if desktop else Color("#576173")
	environment.fog_light_energy=.92 if desktop else .55
	environment.fog_height_density=0.0 # camera altitude modifies optical state instead of ground-filling plane
	environment.fog_aerial_perspective=.32 if desktop else .0
	environment.fog_sky_affect=.055;environment.fog_sun_scatter=.08 if desktop else .0
	environment.volumetric_fog_enabled=desktop and quality
	environment.volumetric_fog_density=.00017 if environment.volumetric_fog_enabled else 0.0
	environment.volumetric_fog_albedo=Color("#afb3b6")
	environment.volumetric_fog_length=260.0
	environment.volumetric_fog_anisotropy=.32;environment.volumetric_fog_sky_affect=.025
	environment.glow_enabled=desktop and quality
	environment.glow_intensity=.18;environment.glow_bloom=.018
	# Preserve physical emissive lava lighting, no blanket orange ambiance.
	var start_alt:float=altitude_for_world_y(w.height(MountainWorld.START,0))
	_apply_haze(start_alt,true)
	_select_vents()
	if visual:_build_plume_visual()
	# Actual user-selectable advanced desktop cloud profile, same source and
	# sunlight. Native compute stays opt-in; production GL never uses it.
	if desktop and OutdoorAtmospherePilot.active(self):
		var pilot:=OutdoorAtmospherePilot.new();pilot.name="CalderaSkyPilot";add_child(pilot)
		pilot.configure(environment,sunlight,photo,start_alt,altitude_for_world_y(0.0),true,false,.38 if style==2 else 0.0,"volcanic")

func _select_vents()->void:
	var candidates:Array[Vector3]=[]
	if terrain.regional_profile is KilaueaSurveyRegion:
		for pool in KilaueaSurveyRegion.AUTHORED_HAZARDS:candidates.append(Vector3(pool.x,pool.y,28.0))
	elif terrain.regional_profile is CalderaRadialRegion:
		# Main actual lava pool at crater centre, two smaller distant pools.
		candidates=[Vector3(50,0,145),Vector3(-680,350,68),Vector3(500,-700,82),Vector3(920,520,65)]
	elif terrain.regional_profile is CalderaRegion:
		candidates=[Vector3(140,145,85),Vector3(480,-230,105),Vector3(820,180,80),Vector3(1650,365,65)]
	else:
		for x in [18.0,64.0,118.0]:candidates.append(Vector3(x,8.0+2.0*sin(x*.14),28.0 if x==18.0 else 17.0))
	for c in candidates:
		var point:=Vector3(c.x,terrain.height(c.x,c.y),c.y)
		if terrain.surface_kind(point.x,point.z)!="LAVA":point=terrain.caldera_near_lava(point,50.0 if has_region else 8.0)
		if not point.is_finite() or terrain.surface_kind(point.x,point.z)!="LAVA":continue
		point.y=terrain.surface_fx_height(point.x,point.z)+.18
		vents.append({"anchor":point,"height":c.z,"wind":Vector2(.71,.64).normalized(),"spread":.36*c.z,"seed":float(vents.size())*.173})

func _build_plume_visual()->void:
	var puff_count:=20 if desktop and detailed else 15
	var mult:=MultiMesh.new();mult.transform_format=MultiMesh.TRANSFORM_3D;mult.use_colors=true;mult.use_custom_data=true
	var quad:=QuadMesh.new();quad.size=Vector2.ONE;mult.mesh=quad;mult.instance_count=vents.size()*puff_count
	plume_batch=MultiMeshInstance3D.new();plume_batch.name="GroundedVolcanicPlumes";plume_batch.multimesh=mult;plume_batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume_material=ShaderMaterial.new();plume_material.shader=PLUME_SHADER;plume_material.render_priority=1;plume_material.set_shader_parameter("scene_luminance",1.0 if refined_plume() else (7200.0 if desktop else 1.0))
	plume_batch.material_override=plume_material;add_child(plume_batch)
	# Actual lit participating-medium volume close to main crater, with
	# world-space far plume impostors across terrain beyond the fog range.
	if desktop and detailed and not vents.is_empty():
		var vent:Dictionary=vents[0]
		for i in 4:
			var f:float=(float(i)+.5)/4.0
			var pose:=plume_pose(vent,f,0.0,0.0)
			var fog:=FogVolume.new();fog.name="VolcanicFogLobe%d"%i;fog.shape=RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
			fog.size=Vector3(pose.width*.87,vent.height*.34,pose.width*.87)
			var m:=FogMaterial.new();m.albedo=Color("#b7b9b9");m.density=lerpf(.035,.013,f);m.edge_fade=.37
			m.density_texture=load("res://addons/clayjohn_clouds/original_large.png");fog.material=m
			fog.position=pose.position;add_child(fog);fog_nodes.append(fog)
	_upload_plumes(puff_count,0.0)

static func plume_pose(vent:Dictionary,f:float,phase:float,jitter:float)->Dictionary:
	var h:float=vent.height;var w:Vector2=vent.wind;var base:Vector3=vent.anchor
	var rise:=clampf(f,0.0,1.0)
	var wind_drift:=h*.55*pow(rise,1.48)
	var cross:=sin(rise*14.0+float(vent.seed)*30.0+phase*.06)*h*.042*rise
	var p:=base+Vector3(w.x*wind_drift-w.y*cross,h*rise,w.y*wind_drift+w.x*cross)
	p+=Vector3(w.y,-.2,w.x)*jitter*h*.012*rise
	var width:=maxf(2.4,h*lerpf(.063,.43,pow(rise,.8)))
	return {"position":p,"width":width,"height":width*lerpf(1.3,.80,rise)}

func _upload_plumes(count:int,t:float)->void:
	if not is_instance_valid(plume_batch):return
	var index:=0
	for vent in vents:
		for i in count:
			# Continuous self-replacing puffs. They fade at both base/top and
			# never teleport a visible solid sprite when wrapping.
			var f:=fposmod((float(i)+.4)/count+t*(.014 if has_region else .028),1.0)
			var pose:=plume_pose(vent,f,t,sin(float(i)*7.1+vent.seed*33.0))
			var fade:=smoothstep(0.0,.07,f)*(1.0-smoothstep(.78,1.0,f))
			var c:=Color("#787e81").lerp(Color("#d0d1ce"),smoothstep(.05,.70,f))
			c.a=fade*lerpf(.50,.29,f)
			# Slight near-fog overlap compensation; keep silhouette readable
			# even when actual camera is outside the desktop froxel range.
			if desktop and not fog_nodes.is_empty() and index<count:c.a*=.78
			plume_batch.multimesh.set_instance_transform(index,Transform3D(Basis.IDENTITY.scaled(Vector3(pose.width,pose.height,1.0)),pose.position))
			plume_batch.multimesh.set_instance_color(index,c)
			plume_batch.multimesh.set_instance_custom_data(index,Color(fposmod(float(i)*.163+vent.seed,.99),0,0,1))
			index+=1
	plume_material.set_shader_parameter("visual_clock",t)
	for i in fog_nodes.size():
		var pose:=plume_pose(vents[0],(float(i)+.5)/4.0,t,0.0)
		fog_nodes[i].position=pose.position

func _apply_haze(altitude:float,force:=false)->void:
	var h:=roundf(maxf(0.0,altitude)/25.0)*25.0
	if not force and h==last_altitude:return
	last_altitude=h
	var density:=density_at(h,has_region)
	if cooled_margin():
		# Plausible clear volcanic air, with concentrated steam at vents;
		# stage-scale optical art profile, not measured volcanic gas.
		density=.00012+.00024*exp(-h/1600.0)
	environment.fog_density=density
	latest={"altitude_proxy_m":h,"fog_density_per_m":density,"transmission_20m":transmission(20.0,density),"transmission_1000m":transmission(1000.0,density),"visibility_proxy_m":3.912/density,"sun_lux":sunlight.light_intensity_lux,"physical":desktop,"volumetric":environment.volumetric_fog_enabled,"sky_source":selected_sky_path()}
func _process(delta:float)->void:
	if not is_instance_valid(terrain):return
	var dt:=delta/maxf(Engine.time_scale,.01);clock+=dt;update_accum+=dt
	if update_accum<.10:return
	update_accum=0.0
	var cam:=get_viewport().get_camera_3d()
	if is_instance_valid(cam):_apply_haze(altitude_for_world_y(cam.global_position.y))
	if visual:_upload_plumes(20 if desktop and detailed else 15,clock)

# Godot's unshaded billboard output is normalized display material color,
# not a physically lit surface. Native evidence showed a 7200 multiplier
# clips it to a luminous white spike. Normalize only the surveyed opt-in.
func refined_plume()->bool:
	return desktop and terrain.regional_profile is KilaueaSurveyRegion and WorldPreviewProfile.enabled("--kilauea-lava-surface") and WorldPreviewProfile.enabled("--kilauea-crust-refinement")

func cooled_margin()->bool:
	return refined_plume() and WorldPreviewProfile.enabled("--kilauea-cooled-margin")
func altitude_for_world_y(y:float)->float:
	return y+(KilaueaSurveyRegion.DATUM if cooled_margin() else DATUM_PROXY)

# Art-directed clear day under explicitly measured panorama solar direction.
# Isolated surveyed native pilot; original cloudy physical/Web profile intact.
func clear_day()->bool:
	return cooled_margin() and WorldPreviewProfile.enabled("--kilauea-clear-day")
func selected_sky_path()->String:
	return CLEAR_SKY if clear_day() else SOURCE_SKY
func selected_sun_direction()->Vector3:
	return OutdoorAtmospherePilot.direction(deg_to_rad(CLEAR_SUN_AZIMUTH),CLEAR_SUN_ELEVATION) if clear_day() else sun_direction()
