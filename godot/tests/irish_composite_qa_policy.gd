extends RefCounted
## QA-only policy witness; never mutates runtime, save, settings or controls.
const COMMON:Array[StringName]=[&"irish_starter_terrain_review",&"irish_starter_playfield",&"irish_yielding_props_review",&"first_career_impact_feedback",&"irish_starter_hard_clearance",&"skate_handheld_review",&"irish_living_meadow",&"irish_opening_habitat_review",&"irish_meadow_daylight_review"]
const OPTIONAL:Array[StringName]=[&"irish_rolling_meadows",&"irish_meadow_natural_banks",&"irish_meadow_render_lod_review",&"irish_meadow_water_art",&"irish_lush_pasture",&"irish_habitat_mosaic",&"irish_meadow_distance_habitat_review",&"irish_starter_source_props",&"irish_starter_flat_cartons",&"irish_starter_ramp_shoulders",&"irish_far_geomorphology",&"irish_broad_field_habitat",&"irish_pasture_render_detail",&"irish_meadow_afternoon_review"]
static func receipt(game:Node3D,arm:String)->Dictionary:
	var expected:=arm=="positive"
	var flags:Dictionary={}
	var valid:=arm in ["stock","positive","negative"] and OS.get_cmdline_user_args().has("--v04-world-preview")
	for id in COMMON+OPTIONAL:
		var common:=id in COMMON
		var want:=common or expected
		var cli:Variant=ExperimentalFeatures.cli_decision(id)
		var want_cli:Variant=true if common else (null if arm=="stock" else expected)
		var runtime:=ExperimentalFeatures.runtime_requested(id)
		var unavailable:=ExperimentalFeatures.unavailable_reason(id)
		flags[String(id)]={"cli":cli,"runtime":runtime,"unavailable":unavailable}
		valid=valid and cli==want_cli and runtime==want and (not want or unavailable.is_empty())
	var profile:Variant=game.world.regional_profile
	var actual_ramp:bool=is_instance_valid(game.challenges.ramp) and game.challenges.ramp.has_meta("irish_starter_ramp_shoulders")
	var actual_flat:=false
	var first:=game.world.targets.get_node_or_null("B0-STARTER-02") as DescentTarget
	if is_instance_valid(first) and is_instance_valid(first.light_body):
		actual_flat=first.light_body.physical_recipe=="starter_flat_pack"
	var actual:Dictionary={
		"rolling":profile.rolling_meadows_active if profile is IrishRegionalTerrain else false,
		"natural_banks":profile.natural_banks_active if profile is IrishRegionalTerrain else false,
		"far_geomorphology":profile.far_geomorph_active if profile is IrishRegionalTerrain else false,
		"afternoon":game.world.irish_meadow_afternoon_active,
		"safe_ramp_geometry":actual_ramp,
		"actual_first_carton_flat":actual_flat}
	for value in actual.values():valid=valid and value==expected
	return {"arm":arm,"all_flags":flags,"actual_world":actual,"valid":valid}
