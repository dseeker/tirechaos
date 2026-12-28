class_name DesktopVisualQuality
extends RefCounted
## Forward+ desktop presets. Keep browser Compatibility on its original tier.
const SUN_GROUP := "desktop_quality_sun"
const STANDALONE_SHADOW_META := "standalone_authored_shadow_range_m"
const OUTDOOR_ENV_GROUP := "desktop_ordinary_outdoor_environment"
const OUTDOOR_AUTHORED_META := "ordinary_outdoor_authored_effects"
const OUTDOOR_BIOME_META := "ordinary_outdoor_biome"
const OUTDOOR_DYNAMIC_VOLUME_META := "ordinary_outdoor_authored_dynamic_volume"
const SURVEYED_ENV_GROUP := "desktop_surveyed_daylight_environment"
const SURVEYED_META := "surveyed_daylight_stage"
const SURVEYED_FLAG := "--surveyed-cinema-lighting"
const SOLAR_IBL_SHADER := preload("res://shaders/outdoor_sky.gdshader")
const PROFILES := [
	{"label":"Performance", "scale":0.75, "msaa":Viewport.MSAA_DISABLED, "taa":false, "screen_aa":Viewport.SCREEN_SPACE_AA_SMAA, "anisotropy":Viewport.ANISOTROPY_8X, "shadow_atlas":2048, "shadow_filter":RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, "shadow_distance":72.0},
	{"label":"Balanced", "scale":0.90, "msaa":Viewport.MSAA_DISABLED, "taa":true, "screen_aa":Viewport.SCREEN_SPACE_AA_DISABLED, "anisotropy":Viewport.ANISOTROPY_16X, "shadow_atlas":4096, "shadow_filter":RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, "shadow_distance":88.0},
	{"label":"High", "scale":1.0, "msaa":Viewport.MSAA_2X, "taa":true, "screen_aa":Viewport.SCREEN_SPACE_AA_DISABLED, "anisotropy":Viewport.ANISOTROPY_16X, "shadow_atlas":4096, "shadow_filter":RenderingServer.SHADOW_QUALITY_SOFT_HIGH, "shadow_distance":96.0},
	{"label":"Ultra", "scale":1.15, "msaa":Viewport.MSAA_4X, "taa":true, "screen_aa":Viewport.SCREEN_SPACE_AA_DISABLED, "anisotropy":Viewport.ANISOTROPY_16X, "shadow_atlas":8192, "shadow_filter":RenderingServer.SHADOW_QUALITY_SOFT_ULTRA, "shadow_distance":110.0}
]

static func active() -> bool:
	return not OS.has_feature("web") and (DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()=="forward_plus")

static func profile(index:int)->Dictionary:
	return PROFILES[clampi(index,0,PROFILES.size()-1)]

static func apply_viewport(viewport:Viewport,index:int,apply_server:=true)->void:
	var p:=profile(index)
	viewport.scaling_3d_mode=Viewport.SCALING_3D_MODE_BILINEAR
	# Avoid surprising VRAM spikes at 4K. Ultra still uses 4x MSAA at native 4K.
	var viewport_size:=viewport.get_visible_rect().size
	var window_size:=Vector2(DisplayServer.window_get_size())
	if window_size.x*window_size.y>viewport_size.x*viewport_size.y: viewport_size=window_size
	viewport.scaling_3d_scale=minf(float(p.scale),1.0) if viewport_size.x*viewport_size.y>=7000000.0 else float(p.scale)
	viewport.msaa_3d=p.msaa
	viewport.use_taa=p.taa
	viewport.screen_space_aa=p.screen_aa
	viewport.anisotropic_filtering_level=p.anisotropy
	if apply_server and DisplayServer.get_name()!="headless":
		RenderingServer.directional_shadow_atlas_set_size(p.shadow_atlas,true)
		RenderingServer.directional_soft_shadow_filter_set_quality(p.shadow_filter)
		RenderingServer.positional_soft_shadow_filter_set_quality(p.shadow_filter)

static func apply_sun(sun:DirectionalLight3D,index:int,contact:bool)->void:
	var p:=profile(index)
	# Focus raster resolution on the moving camera's actual subject. A long
	# shadow distance starves the nearest cascade. Godot stabilizes PSSM via
	# texel quantization; blended splits keep the cascade transition gradual.
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	# Surveyed mountains need a little more distant terrain coverage; keep
	# the first three cascade end distances identical to their ordinary-world
	# quality preset, allowing only the farthest split to extend 50%.
	var surveyed:=sun.has_meta(SURVEYED_META)
	var span:=1.5 if surveyed else 1.0
	sun.directional_shadow_max_distance=float(p.shadow_distance)*span
	# Small standalone arenas do not need a longer shadow map than their
	# original stage; a short cap keeps raster precision concentrated on it.
	if sun.has_meta(STANDALONE_SHADOW_META):
		sun.directional_shadow_max_distance=minf(sun.directional_shadow_max_distance,float(sun.get_meta(STANDALONE_SHADOW_META)))
	sun.directional_shadow_split_1=0.075/span
	sun.directional_shadow_split_2=0.22/span
	sun.directional_shadow_split_3=0.48/span
	sun.directional_shadow_blend_splits=true
	sun.directional_shadow_fade_start=0.80
	sun.shadow_bias=0.045
	sun.shadow_normal_bias=0.43 if surveyed else 0.50
	# Screen-space contact shadows see opaque grass even when its hardware
	# casting is disabled. Start without that second noisy pass, retaining
	# terrain/macro occlusion and real stable shadows, and expose an A/B switch.
	sun.shadow_contact_shadows_allow=contact and index>=2
	sun.shadow_contact_shadows_blur=2.4

# Experimental contact/readability look, not a graphics preset or release
# default. Keep the existing physically matched sky, sun and exposure; only
# rebalance indirect fill and local occlusion. Do not apply to surveyed rocky
# / volcanic / snow worlds with their dedicated photometric calibration.
const OUTDOOR_CONTACT_FLAG := "--desktop-outdoor-contact-look"

static func apply_outdoor_contact_look(environment:Environment,biome:int,detailed:bool,renderer:String,physical_units:bool,requested:bool)->bool:
	if not requested or OS.has_feature("web") or renderer!="forward_plus" or not physical_units or not detailed or biome not in [0,1] or environment==null:
		return false
	if environment.ambient_light_source!=Environment.AMBIENT_SOURCE_SKY or environment.tonemap_mode!=Environment.TONE_MAPPER_AGX:
		return false
	# Keep overcast Highland softer than sunny Ireland. This is a relative
	# artistic calibration, not measured geographic sky illuminance. A small
	# direct SSAO contribution approximates unresolved contact occlusion;
	# deliberately avoid the previous noisy grass realtime contact-shadow pass.
	environment.ambient_light_energy*=0.80 if biome==0 else 0.90
	environment.ssao_enabled=true
	environment.ssao_radius=1.28
	environment.ssao_intensity=1.50
	environment.ssao_power=1.50
	environment.ssao_sharpness=0.76
	environment.ssao_light_affect=0.12
	environment.ssao_ao_channel_affect=0.12
	return true

static func try_outdoor_contact_look(environment:Environment,biome:int,detailed:bool)->bool:
	# Headless reports dummy renderer: allow source QA to call the pure resource
	# policy directly, not pretend a rendered Forward+ frame was produced.
	return apply_outdoor_contact_look(environment,biome,detailed,RenderingServer.get_current_rendering_method(),bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)),ExperimentalFeatures.runtime_requested(&"outdoor_contact_grade"))

# Deliberate A/B pilot: do not touch the previous WebGL/Compatibility scene,
# physical camera EV, authored terrain, physics, or records.
static func surveyed_allowed(requested:bool,renderer:String,web:bool,physical:bool)->bool:
	return requested and renderer=="forward_plus" and not web and physical

static func surveyed_enabled()->bool:
	var renderer:="forward_plus" if DisplayServer.get_name()=="headless" else RenderingServer.get_current_rendering_method()
	return surveyed_allowed(ExperimentalFeatures.runtime_requested(&"surveyed_cinema_lighting"),renderer,OS.has_feature("web"),bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)))

static func install_surveyed(owner:Node,en:WorldEnvironment,sun:DirectionalLight3D,stage:int)->bool:
	if not surveyed_enabled() or stage not in [4,5]:return false
	var env:=en.environment
	if env==null or env.sky==null or not en.camera_attributes is CameraAttributesPhysical:return false
	en.set_meta(SURVEYED_META,stage)
	sun.set_meta(SURVEYED_META,stage)
	# The photographed sun remains visible but must not be added as diffuse
	# illumination on top of the explicit photometric DirectionalLight3D.
	# Swiss already uses this calibrated shader; Everest used raw Panorama.
	if env.sky.sky_material is PanoramaSkyMaterial:
		var photo:Texture2D=env.sky.sky_material.panorama
		if photo!=null:
			var calibrated:=ShaderMaterial.new()
			calibrated.shader=SOLAR_IBL_SHADER
			calibrated.set_shader_parameter("panorama",photo)
			env.sky.sky_material=calibrated
	# Ground/horizon haze remains tied to the original stage extinction.
	# Only reduce the additional layer over the photographed sky itself.
	env.fog_sky_affect=minf(env.fog_sky_affect,.04)
	env.fog_aerial_perspective=maxf(env.fog_aerial_perspective,.20)
	en.add_to_group(SURVEYED_ENV_GROUP)
	sun.add_to_group(SUN_GROUP)
	var settings:=owner.get_node_or_null("/root/PlayerSettings") if owner.is_inside_tree() else null
	var index:int=int(settings.values.get("quality",2)) if is_instance_valid(settings) else 2
	var contact:bool=bool(settings.values.get("contact_shadows",false)) if is_instance_valid(settings) else false
	apply_sun(sun,index,contact)
	apply_surveyed_environment(en,index)
	return true

static func apply_surveyed_environment(en:WorldEnvironment,index:int)->void:
	if not en.has_meta(SURVEYED_META) or en.environment==null:return
	var tier:=clampi(index,0,3)
	var stage:int=en.get_meta(SURVEYED_META)
	var env:=en.environment
	# Small contact radii show rock/snow shape without painting meter-wide
	# dark halos. Indirect screen-space bounce remains subtle; no screen-space
	# GI claims are made for distant terrain outside the camera.
	env.ssao_enabled=tier>=1
	env.ssao_radius=[.9,1.1,1.35,1.5][tier]
	env.ssao_intensity=[0.0,.62,.88,1.0][tier]
	env.ssao_sharpness=.66
	env.ssil_enabled=tier>=2
	env.ssil_radius=2.4
	env.ssil_intensity=[0.0,0.0,.35,.48][tier]
	# Keep the long-range distance-fog shader's authored altitude profile
	# rather than replacing it with a dense blanket. A small near-field
	# volumetric contribution only on desktop High/Ultra gives sun separation
	# and self-shadowed moist air, not another opaque layer of white haze.
	env.volumetric_fog_enabled=tier>=2
	env.volumetric_fog_density=.000045 if stage==4 else .000018
	env.volumetric_fog_albedo=env.fog_light_color
	env.volumetric_fog_length=115.0 if tier==2 else 150.0
	env.volumetric_fog_anisotropy=.35
	env.volumetric_fog_temporal_reprojection_amount=.65
	# Avoid replacing the sky or changing its calibrated exposure. If an
	# atmosphere experiment is already running a realtime cubemap, preserve
	# its renderer-specific size/mode contract.
	if env.sky!=null and env.sky.process_mode!=Sky.PROCESS_MODE_REALTIME:
		env.sky.radiance_size=Sky.RADIANCE_SIZE_256 if tier>=2 else Sky.RADIANCE_SIZE_128
		env.sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL

static func surveyed_report(en:WorldEnvironment)->Dictionary:
	var env:=en.environment
	var sky_material:=env.sky.sky_material if is_instance_valid(env.sky) else null
	return {"stage":int(en.get_meta(SURVEYED_META,-1)),"tonemap":env.tonemap_mode,"fog_density":env.fog_density,
		"fog_sky_affect":env.fog_sky_affect,"ssao":env.ssao_enabled,"ssao_radius_m":env.ssao_radius,
		"ssil":env.ssil_enabled,"ssil_radius_m":env.ssil_radius,"volumetric_fog":env.volumetric_fog_enabled,
		"volumetric_fog_density":env.volumetric_fog_density,"volumetric_fog_length_m":env.volumetric_fog_length,
		"physical_exposure":en.camera_attributes is CameraAttributesPhysical,
		"sky_shader":sky_material.shader.resource_path if sky_material is ShaderMaterial else "",
		"sky_radiance_size":env.sky.radiance_size if is_instance_valid(env.sky) else -1}

# Ordinary MountainWorld lighting is already calibrated per biome, including
# dedicated Dolomite/Caldera and opt-in sky/contact experiments. Snapshot
# the *actual* authored effect enables only after those overrides have run;
# never overwrite their numeric parameters or force an unauthored effect on.
static func outdoor_budget_allowed(renderer:String,web:bool,physical:bool)->bool:
	return renderer=="forward_plus" and not web and physical

static func outdoor_effects(env:Environment)->Dictionary:
	return {"ssao":env.ssao_enabled,"ssil":env.ssil_enabled,"volumetric_fog":env.volumetric_fog_enabled,"glow":env.glow_enabled}

static func install_outdoor_budget(owner:Node,en:WorldEnvironment,biome:int)->bool:
	var renderer:="forward_plus" if DisplayServer.get_name()=="headless" else RenderingServer.get_current_rendering_method()
	if biome<0 or biome>5 or not outdoor_budget_allowed(renderer,OS.has_feature("web"),bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false))):return false
	var env:=en.environment
	if env==null or not en.camera_attributes is CameraAttributesPhysical:return false
	if not en.has_meta(OUTDOOR_AUTHORED_META):
		en.set_meta(OUTDOOR_AUTHORED_META,outdoor_effects(env))
		en.set_meta(OUTDOOR_BIOME_META,biome)
		# Atmospheric altitude updates must keep this authored parameter
		# current even while the Performance/Balanced UI disables rendering.
		env.set_meta(OUTDOOR_DYNAMIC_VOLUME_META,env.volumetric_fog_enabled)
	en.add_to_group(OUTDOOR_ENV_GROUP)
	var settings:=owner.get_node_or_null("/root/PlayerSettings") if owner.is_inside_tree() else null
	var index:int=int(settings.values.get("quality",2)) if is_instance_valid(settings) else 2
	apply_outdoor_budget(en,index)
	return true

static func apply_outdoor_budget(en:WorldEnvironment,index:int)->void:
	if not en.has_meta(OUTDOOR_AUTHORED_META) or en.environment==null:return
	var tier:=clampi(index,0,3)
	var authored:Dictionary=en.get_meta(OUTDOOR_AUTHORED_META)
	var biome:int=en.get_meta(OUTDOOR_BIOME_META)
	var env:=en.environment
	env.ssao_enabled=bool(authored.ssao) and tier>=1
	env.ssil_enabled=bool(authored.ssil) and tier>=2
	env.volumetric_fog_enabled=bool(authored.volumetric_fog) and tier>=2
	# Keep the visual identity of the emissive volcanic lava; even
	# Performance retains *authored* Caldera glow. Balanced keeps all
	# authored glow. Neither tier overrides the emission itself.
	env.glow_enabled=bool(authored.glow) and (tier>=1 or biome==3)
	# Intentionally do not mutate sky, physical exposure, sun, extinction,
	# effect strengths/radii, lava emission, plumes, particles or materials.

static func outdoor_budget_report(en:WorldEnvironment)->Dictionary:
	var env:=en.environment
	return {"biome":int(en.get_meta(OUTDOOR_BIOME_META,-1)),"authored":en.get_meta(OUTDOOR_AUTHORED_META,{}),"active":outdoor_effects(env),
		"fog_density":env.fog_density,"volumetric_fog_density":env.volumetric_fog_density,"volumetric_fog_length_m":env.volumetric_fog_length,"ssao_radius_m":env.ssao_radius,"ssil_radius_m":env.ssil_radius}
