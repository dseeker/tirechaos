extends RefCounted
## Exact full held ordinary Ireland camera/visual source receipt.
## Runtime property existence is checked before dereference; no assumption
## that registry request equals actual runtime. Failure closes before launch.
const FULL_ON:Array[StringName]=[&"irish_starter_terrain_review",&"irish_starter_playfield",&"irish_yielding_props_review",&"first_career_impact_feedback",&"irish_starter_hard_clearance",&"irish_rolling_meadows",&"skate_handheld_review",&"irish_living_meadow",&"irish_opening_habitat_review",&"irish_meadow_daylight_review",&"irish_meadow_natural_banks",&"irish_meadow_render_lod_review",&"irish_meadow_water_art",&"irish_lush_pasture",&"irish_habitat_mosaic",&"irish_meadow_distance_habitat_review",&"irish_starter_source_props",&"irish_starter_flat_cartons",&"irish_starter_ramp_shoulders",&"irish_far_geomorphology",&"irish_broad_field_habitat",&"irish_pasture_render_detail",&"irish_meadow_pool_riffle",&"irish_meadow_wetbed_review",&"irish_wildlife_pockets",&"irish_opengrass_renderer",&"skate_standoff_review",&"irish_opw_field_relief",&"irish_dense_habitat_corridors",&"irish_physical_woodland_corridors",&"irish_lower_brook_meander",&"irish_meadow_water_optics_review",&"irish_opengrass_art_calibration",&"irish_opengrass_contact_calibration",&"irish_ramp_earth_skin_review",&"irish_mapped_field_pattern_review",&"irish_field_material_review",&"irish_dingle_skyline",&"irish_clear_distance_fog_review",&"impact_fixed_space_gate_review",&"irish_fixed_camera_presentation_review"]
const FORCE_OFF:Array[StringName]=[&"irish_meadow_afternoon_review",&"impact_physics_clock_review",&"irish_field_patchwork_review"]
const DINGLE_SHA:="fa4d80fd0acdd8b0db75038909ac3d88e01b69aa3133bf3cbdaf1489aeee3ffa"
static func _has(o:Object,key:String)->bool:return is_instance_valid(o) and key in o
static func _bool(o:Object,key:String)->bool:return _has(o,key) and bool(o.get(key))
static func receipt(game:Node3D,arm:String)->Dictionary:
	var flags:Dictionary={};var checks:Dictionary={}
	for id in FULL_ON+FORCE_OFF+[&"skate_ready_operator_review"]:
		var want:bool=id in FULL_ON or (id==&"skate_ready_operator_review" and arm=="positive")
		var cli:Variant=ExperimentalFeatures.cli_decision(id)
		var want_cli:Variant=want if id!=&"skate_ready_operator_review" or arm!="stock" else null
		var active:=ExperimentalFeatures.runtime_requested(id);var reason:=ExperimentalFeatures.unavailable_reason(id)
		flags[String(id)]={"cli":cli,"runtime":active,"unavailable":reason,"expected":want}
		checks["flag:"+String(id)]=cli==want_cli and active==want and (not want or reason.is_empty())
	checks["world_preview"]="--v04-world-preview" in OS.get_cmdline_user_args()
	var profile:Variant=game.world.regional_profile
	checks["actual_ordinary_procedural_source"]=profile is IrishRegionalTerrain and not profile is IrishMappedTerrain
	var actual:Dictionary={}
	for key in ["rolling_meadows_active","natural_banks_active","pool_riffle_active","opw_field_relief_active","far_geomorph_active","lower_brook_active","dingle_apron_active"]:
		actual[key]={"property_present":_has(profile,key),"actual":_bool(profile,key)}
		checks["property:"+key]=bool(actual[key].property_present) and bool(actual[key].actual)
	var dingle:Variant=profile.get("dingle_apron_field") if _has(profile,"dingle_apron_field") else null
	var dingle_sha:String=str(dingle.get("source_sha")) if _has(dingle,"source_sha") else ""
	checks["actual_dingle_source_digest"]=dingle_sha==DINGLE_SHA
	var upland_snapshot:Dictionary=game.world.regional_upland_landscape.snapshot() if is_instance_valid(game.world.regional_upland_landscape) else {}
	var living:Dictionary=upland_snapshot.get("living_meadow",{})
	var mosaic:Dictionary=living.get("mosaic",{})
	var broad:Dictionary=mosaic.get("broad_field",{})
	var mapped:Dictionary=broad.get("field_patchwork",{})
	checks["actual_mapped_class_source"]=bool(mapped.get("source_ok",false)) and str(mapped.get("class_raw_sha256",""))=="75982de1d07662b43898741adf34f34e400dde45f135969ea7ac619cfd9d73bc" and str(mapped.get("root_raw_sha256",""))=="9c86d2e08124859a768fedb16c0522ca0f6bd5dda88abb818121f769c789a48c"
	checks["actual_mapped_source_counts"]=int(mapped.get("source_hedge_centers",-1))==6951 and int(mapped.get("source_hedge_components",-1))==74 and int(mapped.get("actual_selected_roots",-1))==4876 and int(mapped.get("actual_dry_eligible_roots",-1))==5553
	checks["actual_mapped_not_procedural_hedge_duplicates"]=int(broad.get("allocated_dense_corridor_roots",-1))==4876 and int(broad.get("allocated_dense_connected_roots",-1))==0 and not bool(mapped.get("terrain_source_switch",true)) and int(mapped.get("physics_or_score_writes",-1))==0 and int(broad.get("new_solid_trees",-1))==0
	var grass:Dictionary=living.get("open_grass",{})
	checks["actual_open_grass_source_and_both_calibrations"]=bool(grass.get("source_ok",false)) and bool(grass.get("calibrated_art",false)) and bool(grass.get("calibrated_contact",false)) and int(grass.get("physics_or_score_writes",-1))==0
	var art:Variant=game.world.regional_landcover_art
	var art_source:String=str(art.get("field_material_source")) if _has(art,"field_material_source") else ""
	checks["actual_field_material_source"]=_bool(art,"field_material_active") and art_source=="mapped_wicklow_actual"
	var lower:Dictionary=art.get("wetbed_lower_recipe") if _has(art,"wetbed_lower_recipe") else {}
	var reaches:PackedVector4Array=lower.get("wetbed_lower_reach_a",PackedVector4Array())
	checks["actual_lower_wetbed_nine_reach"]=_bool(art,"wetbed_active") and reaches.size()==9 and not lower.has("invalid")
	checks["actual_water_optics"]=game.world.has_method("_irish_water_optics_active") and bool(game.world.call("_irish_water_optics_active"))
	var fog:float=game.world.env.fog_density if is_instance_valid(game.world.env) else -1.
	checks["actual_distance_fog"]=is_equal_approx(fog,.00020) and not game.world.irish_meadow_afternoon_active
	var woods:Array[String]=[]
	for body in game.get_tree().get_nodes_in_group("terrain_obstacle"):
		if str(body.name).begins_with("IrishWoodland_"):woods.append(str(body.name))
	woods.sort()
	var wildlife:Array[String]=[]
	for animal in game.world.wildlife:
		if is_instance_valid(animal) and str(animal.target_id).begins_with("B0-HABITAT-WILD-"):wildlife.append(str(animal.target_id))
	wildlife.sort()
	var target_ids:Array[String]=[]
	for target in game.world.targets.get_children():
		if target is DescentTarget:target_ids.append(str(target.target_id))
	target_ids.sort()
	checks["actual_32_wildlife_and_48_existing_wood_bodies"]=wildlife.size()==32 and woods.size()==48
	checks["actual_224_source_targets"]=target_ids.size()==224
	var ramp:StaticBody3D=game.challenges.ramp
	var skin:Dictionary=ramp.get_meta("irish_ramp_earth_skin",{}) if is_instance_valid(ramp) else {}
	checks["actual_earth_ramp_cosmetic"]=bool(skin.get("visual_only",false)) and int(skin.get("center_triangles",0))==12 and int(skin.get("shoulder_triangles",0))==144 and int(skin.get("hidden_painted_bars",0))==6 and is_instance_valid(ramp) and ramp.has_meta("irish_starter_ramp_shoulders") and game.challenges.rings.size()==8
	checks["actual_fixed_camera_space_runtime"]=game._fixed_space_cinematic_gate_enabled() and game._fixed_camera_presentation_enabled()
	var valid:=true
	for item in checks.values():valid=valid and bool(item)
	return {"valid":valid,"checks":checks,"flags":flags,"actual_terrain_properties":actual,"actual_dingle_source_sha":dingle_sha,"actual_mapped_pattern":mapped,"actual_mapped_corridor_roots":broad.get("allocated_dense_corridor_roots",-1),"actual_procedural_connected_roots":broad.get("allocated_dense_connected_roots",-1),"actual_field_material_source":art_source,"actual_lower_wetbed_reaches":reaches.size(),"actual_fog_density":fog,"actual_grass_source_and_calibrations":grass,"actual_wood_ids":woods,"actual_wildlife_ids":wildlife,"actual_target_ids":target_ids,"actual_earth_ramp":skin,"wood_no_contact_independent_gate_unqualified":true}
