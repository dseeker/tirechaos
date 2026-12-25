class_name WebProfile
extends RefCounted
## Renderer-specific visual budget; never changes terrain, tire specs,
## collision shapes, scores, progression, replay or physical tick rate.
static func compatibility() -> bool:
	return OS.has_feature("web") or (DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()=="gl_compatibility")

static func apply_environment(world:WorldEnvironment,ambient:Color=Color("#e4e6ed"),energy:float=0.58) -> void:
	if not compatibility(): return
	var env:=world.environment
	if env==null: return
	# WebGL cannot render Forward+ effects. Retain the authored sky and sun
	# with non-photometric energy on the WEB platform, not underexposed lux.
	env.ssao_enabled=false
	env.ssil_enabled=false
	env.ssr_enabled=false
	env.sdfgi_enabled=false
	env.volumetric_fog_enabled=false
	env.glow_enabled=false
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=ambient
	env.ambient_light_energy=energy
	env.ambient_light_sky_contribution=0.15
	env.background_intensity=1.0
	env.background_energy_multiplier=0.82
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=1.05
	world.camera_attributes=null

static func apply_sun(light:DirectionalLight3D,color:Color=Color("#fff4d9"),energy:float=1.8) -> void:
	if not compatibility(): return
	light.light_color=color
	light.light_energy=energy
	light.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	light.directional_shadow_max_distance=minf(light.directional_shadow_max_distance,85.0)

static func apply_lamp(light:OmniLight3D,energy:float=1.15) -> void:
	if not compatibility(): return
	light.light_energy=energy
	light.shadow_enabled=false
