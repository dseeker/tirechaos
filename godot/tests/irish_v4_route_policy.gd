extends RefCounted
## Exact v4 QA-only feature receipt; no runtime writes or altered launch.
const COMMON:Array[StringName]=[&"irish_starter_terrain_review",&"irish_starter_playfield",&"irish_yielding_props_review",&"first_career_impact_feedback",&"irish_starter_hard_clearance",&"skate_handheld_review",&"irish_living_meadow",&"irish_opening_habitat_review",&"irish_meadow_daylight_review"]
const OPTIONAL:Array[StringName]=[&"irish_rolling_meadows",&"irish_meadow_natural_banks",&"irish_meadow_render_lod_review",&"irish_meadow_water_art",&"irish_lush_pasture",&"irish_habitat_mosaic",&"irish_meadow_distance_habitat_review",&"irish_starter_source_props",&"irish_starter_flat_cartons",&"irish_starter_ramp_shoulders",&"irish_far_geomorphology",&"irish_broad_field_habitat",&"irish_pasture_render_detail",&"irish_meadow_pool_riffle",&"irish_meadow_wetbed_review",&"irish_wildlife_pockets",&"irish_opengrass_renderer",&"skate_standoff_review",&"irish_opw_field_relief",&"irish_dense_habitat_corridors",&"irish_physical_woodland_corridors"]
const FORCE_OFF:Array[StringName]=[&"irish_meadow_afternoon_review",&"impact_physics_clock_review"]
static func receipt(game:Node3D,arm:String)->Dictionary:
	var expected:=arm in ["positive","no_wood"]
	var wood_expected:=arm=="positive"
	var flags:Dictionary={}
	var valid:=arm in ["stock","positive","negative","no_wood"] and OS.get_cmdline_user_args().has("--v04-world-preview")
	for id in COMMON+OPTIONAL+FORCE_OFF:
		var common:=id in COMMON
		var force_off:=id in FORCE_OFF or (id==&"irish_physical_woodland_corridors" and arm=="no_wood")
		var want:=not force_off and (common or expected)
		var cli:Variant=ExperimentalFeatures.cli_decision(id)
		var want_cli:Variant=false if force_off else (true if common else (null if arm=="stock" else expected))
		var runtime:=ExperimentalFeatures.runtime_requested(id)
		var unavailable:=ExperimentalFeatures.unavailable_reason(id)
		flags[String(id)]={"cli":cli,"runtime":runtime,"unavailable":unavailable}
		valid=valid and cli==want_cli and runtime==want and (not want or unavailable.is_empty())
	var profile:Variant=game.world.regional_profile
	var actual_ramp:bool=is_instance_valid(game.challenges.ramp) and game.challenges.ramp.has_meta("irish_starter_ramp_shoulders")
	var actual_flat:=false
	var first:=game.world.targets.get_node_or_null("B0-STARTER-02") as DescentTarget
	if is_instance_valid(first) and is_instance_valid(first.light_body):actual_flat=first.light_body.physical_recipe=="starter_flat_pack"
	var woods:Array[String]=[]
	for body in game.get_tree().get_nodes_in_group("terrain_obstacle"):
		if str(body.name).begins_with("IrishWoodland_"):woods.append(str(body.name))
	woods.sort()
	var wildlife:Array[String]=[]
	for animal in game.world.wildlife:
		if str(animal.target_id).begins_with("B0-HABITAT-WILD-"):wildlife.append(str(animal.target_id))
	wildlife.sort()
	var wetbed:bool=is_instance_valid(game.world.regional_landcover_art) and game.world.regional_landcover_art.wetbed_active
	var actual:Dictionary={"rolling":profile.rolling_meadows_active if profile is IrishRegionalTerrain else false,
		"natural_banks":profile.natural_banks_active if profile is IrishRegionalTerrain else false,
		"far_geomorphology":profile.far_geomorph_active if profile is IrishRegionalTerrain else false,
		"pool_riffle":profile.pool_riffle_active if profile is IrishRegionalTerrain else false,
		"opw_field_relief":profile.opw_field_relief_active if profile is IrishRegionalTerrain else false,
		"wetbed":wetbed,"wildlife_pockets":wildlife.size()>=24,"physical_wood":not woods.is_empty(),
		"afternoon":game.world.irish_meadow_afternoon_active,"physics_clock":game._physics_cinematic_clock_enabled(),
		"safe_ramp_geometry":actual_ramp,"actual_first_carton_flat":actual_flat}
	for key in actual:
		var want:=false if key in ["afternoon","physics_clock"] else (wood_expected if key=="physical_wood" else expected)
		valid=valid and actual[key]==want
	var standoff:float=game.camera.skate.handheld_ordinary_range_m
	if expected:valid=valid and is_equal_approx(standoff,2.35)
	return {"arm":arm,"all_flags":flags,"actual_world":actual,"actual_wood_ids":woods,"actual_wildlife_ids":wildlife,"actual_skate_standoff_m":standoff,"valid":valid}
