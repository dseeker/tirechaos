class_name DesktopVisualQuality
extends RefCounted
## Forward+ desktop presets. Keep browser Compatibility on its original tier.
const SUN_GROUP := "desktop_quality_sun"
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
	sun.directional_shadow_max_distance=p.shadow_distance
	sun.directional_shadow_split_1=0.075
	sun.directional_shadow_split_2=0.22
	sun.directional_shadow_split_3=0.48
	sun.directional_shadow_blend_splits=true
	sun.directional_shadow_fade_start=0.80
	sun.shadow_bias=0.045
	sun.shadow_normal_bias=0.50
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
	return apply_outdoor_contact_look(environment,biome,detailed,RenderingServer.get_current_rendering_method(),bool(ProjectSettings.get_setting("rendering/lights_and_shadows/use_physical_light_units",false)),OUTDOOR_CONTACT_FLAG in OS.get_cmdline_user_args())
