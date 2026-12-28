extends SceneTree
const Clear=preload("res://scripts/industrial_quarry_clear_air_preview.gd")
func props(env:Environment)->Array:
	return [env.fog_enabled,env.fog_mode,env.fog_light_color,env.fog_light_energy,env.fog_sky_affect,env.fog_sun_scatter,env.fog_height_density,env.volumetric_fog_enabled,env.volumetric_fog_density,env.volumetric_fog_length,env.tonemap_mode,env.tonemap_exposure,env.background_intensity,env.ambient_light_source,env.ambient_light_energy]
func make()->Environment:
	var e:=Environment.new();e.fog_enabled=true;e.fog_density=.00065;e.fog_light_color=Color("#929ba2");e.fog_sky_affect=.035;e.fog_sun_scatter=.055;e.volumetric_fog_enabled=true;e.volumetric_fog_density=.0005;e.volumetric_fog_length=120.;e.tonemap_mode=Environment.TONE_MAPPER_AGX;e.tonemap_exposure=1.;e.background_intensity=12500.;e.ambient_light_source=Environment.AMBIENT_SOURCE_SKY;e.ambient_light_energy=.90;return e
func _initialize()->void:
	var e:=make();var initial:=props(e);var args:=OS.get_cmdline_user_args();var expect:=Clear.FEATURE in args and Clear.NEGATIVE not in args
	assert(Clear.apply(e)==expect and props(e)==initial)
	assert(absf(e.fog_density-(Clear.density_for_mor(Clear.MOR_METRES) if expect else Clear.OLD_DENSITY))<1e-8)
	var depth:=make();depth.fog_mode=Environment.FOG_MODE_DEPTH;var depth_before:=depth.fog_density
	assert(not Clear.apply(depth,PackedStringArray([Clear.FEATURE])) and depth.fog_mode==Environment.FOG_MODE_DEPTH and depth.fog_density==depth_before)
	var other:=make();other.fog_density=.0002;assert(not Clear.apply(other,PackedStringArray([Clear.FEATURE])) and absf(other.fog_density-.0002)<1e-8)
	var disabled:=make();disabled.fog_enabled=false;assert(not Clear.apply(disabled,PackedStringArray([Clear.FEATURE])) and absf(disabled.fog_density-.00065)<1e-8)
	print("QUARRY_CLEAR_AIR_SOURCE ",JSON.stringify({"active":expect,"density":e.fog_density,"mor_metres":-log(.05)/e.fog_density,"other_environment_properties_exact":true,"depth_mode_negative":true,"depth_mode_actual_initial_density":depth_before,"other_density_negative":true,"disabled_negative":true,"rendered":false}));quit(0)
