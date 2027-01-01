extends RefCounted
## Current exact root112 V2-equivalent landscape policy, reused actual source receipts; no camera/physics mutation.
const BINDINGS:Dictionary={"irish_starter_terrain_review":true,"irish_starter_playfield":true,"irish_yielding_props_review":true,"first_career_impact_feedback":true,"irish_starter_hard_clearance":true,"irish_rolling_meadows":true,"skate_handheld_review":true,"irish_living_meadow":true,"irish_opening_habitat_review":true,"irish_meadow_daylight_review":true,"irish_meadow_natural_banks":true,"irish_meadow_render_lod_review":true,"irish_meadow_water_art":true,"irish_lush_pasture":true,"irish_habitat_mosaic":true,"irish_meadow_distance_habitat_review":true,"irish_starter_source_props":true,"irish_starter_flat_cartons":true,"irish_starter_ramp_shoulders":true,"irish_far_geomorphology":true,"irish_broad_field_habitat":true,"irish_pasture_render_detail":true,"irish_meadow_afternoon_review":false,"irish_meadow_pool_riffle":true,"irish_meadow_wetbed_review":true,"irish_wildlife_pockets":true,"irish_opengrass_renderer":true,"skate_standoff_review":true,"irish_opw_field_relief":true,"irish_dense_habitat_corridors":true,"irish_physical_woodland_corridors":true,"impact_physics_clock_review":false,"irish_lower_brook_meander":true,"irish_meadow_water_optics_review":true,"irish_opengrass_art_calibration":true,"irish_opengrass_contact_calibration":true,"irish_ramp_earth_skin_review":true,"irish_mapped_field_pattern_review":true,"irish_field_material_review":true,"irish_dingle_skyline":true,"irish_clear_distance_fog_review":true,"irish_field_patchwork_review":false,"impact_fixed_space_gate_review":true,"irish_fixed_camera_presentation_review":true,"skate_ready_operator_review":true,"irish_glacial_meadow_relief":true,"irish_meadow_water_turbidity_review":true,"irish_opengrass_photoleaf_review":false,"irish_meadow_living_fauna_review":true,"first_career_close_pair_review":true,"irish_mapped_hedge_canopy_review":true,"irish_field_material_distance_review":true,"irish_satellite_field_macro_review":true,"irish_meadow_tributary":true,"irish_meadow_bank_landforms":true,"irish_meadow_bank_surface_review":true,"irish_opengrass_rich_near_canopy_review":false,"irish_actual_riparian_margin_review":true,"skate_swept_sidestep_review":true,"skate_ready_hud_clearance_review":true,"irish_near_meadow_landforms":false,"irish_opengrass_actual_leaf_geometry_review":false,"irish_meadow_bank_eligibility_review":true,"irish_broad_meadow_landforms":true,"irish_natural_film_lighting_review":true,"irish_mapped_hedge_source_detail_review":true,"irish_riparian_near_pond_review":true,"irish_riparian_dense_margin_review":true,"irish_authentic_farm_props_art_review":true,"irish_galvanized_bucket_review":false,"irish_opengrass_short_pasture_species_review":false,"irish_dingle_layered_uplands":true,"irish_dingle_layered_macro_review":false,"skate_all_impact_return_review":true,"skate_airborne_frame_review":true,"skate_reachable_return_review":true,"real_carton_material":true,"irish_deterministic_tire_deformation_review":true,"career_desktop_navigation_clarity_review":true,"career_launch_instrument":true,"career_stock_compact_ready":true,"hud_motion_review":true,"irish_mapped_hedge_bridge_review":false,"irish_opening_fauna_habitat_review":true,"irish_early_meadow_district":true,"irish_broad_meadow_saddles":true,"skate_intimate_mount_review":true,"irish_early_meadow_energy_review":false,"irish_neutral_film_lighting_review":true,"irish_natural_turf_color_review":true,"irish_natural_leaf_color_review":false,"irish_ticknock_daylight_review":false,"irish_satellite_probe_cache_review":true,"irish_starter_carton_art_review":false,"irish_field_height_probe_cache_review":true,"irish_turf_relief_review":false,"irish_dingle_exterior_habitat_review":false}
static func actual_source_receipt(world:MountainWorld)->Dictionary:
	var profile:=world.regional_profile as IrishRegionalTerrain
	var early:Array=[]
	if profile.early_district_active:
		for sector:Dictionary in IrishRegionalTerrain.EARLY_DISTRICT.SECTORS:
			var q:Vector2=sector.world
			var authored:=IrishRegionalTerrain.MEADOWS.rolling(q.x,q.y,profile.lower_brook_active)
			early.append({"id":sector.id,"p":[q.x,q.y],"delta_m":IrishRegionalTerrain.EARLY_DISTRICT.correction(q.x,q.y,profile.opw_field_relief,profile.lower_brook_active,authored),"ground_m":world.height(q.x,q.y)})
	var carton_panels:=0;var carton_bad:=0
	for child in world.find_children("*","MeshInstance3D",true,false):
		var node:=child as MeshInstance3D
		if node==null or node.mesh==null:continue
		for i in node.mesh.get_surface_count():
			var m:=node.get_active_material(i) as ShaderMaterial
			if m==null or m.shader==null or m.shader.resource_path!="res://shaders/carton_source_surface.gdshader":continue
			carton_panels+=1
			var a:Texture2D=m.get_shader_parameter("paper_color") as Texture2D;var b:Texture2D=m.get_shader_parameter("paper_normal") as Texture2D;var c:Texture2D=m.get_shader_parameter("paper_roughness") as Texture2D
			if a==null or a.resource_path!="res://assets/carton_source/Cardboard001_1K-JPG_Color.jpg" or b==null or b.resource_path!="res://assets/carton_source/Cardboard001_1K-JPG_NormalGL.jpg" or c==null or c.resource_path!="res://assets/carton_source/Cardboard001_1K-JPG_Roughness.jpg":carton_bad+=1
	var fauna:Dictionary={}
	var living:=world.regional_upland_landscape.living_meadow
	if is_instance_valid(living.opening_fauna):fauna=living.opening_fauna.snapshot()
	var art:=world.regional_landcover_art
	var mat:=world.ground_material
	var skyline:Array=[]
	for i in 4:
		var mesh:=world.regional_stream.get_node_or_null("ScenicApron_%d"%i) as MeshInstance3D
		if is_instance_valid(mesh) and is_instance_valid(mesh.mesh):skyline.append(mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size())
	return {"early_energy":profile.early_energy_active,"layered_skyline":profile.dingle_layered_apron_active,"layered_posts":profile.dingle_layered_apron_field.values.size(),"layered_sha":profile.dingle_layered_apron_field.source_sha,"skyline_mesh_vertices":skyline,"exterior_habitat":is_instance_valid(world.regional_stream.dingle_exterior_habitat),"macro":art.dingle_macro_active,"neutral_film":world.irish_neutral_film_active,"natural_film":world.irish_natural_film_active,"agx_white":world.env.tonemap_agx_white,"agx_contrast":world.env.tonemap_agx_contrast,"turf_shader":bool(mat.get_shader_parameter("irish_natural_turf_color_review")),"relief":art.turf_relief_active,"bank_bound":is_instance_valid(art.bank_eligibility) and art.wetbank_surface_active,"bank_stats":art.bank_eligibility.stats if is_instance_valid(art.bank_eligibility) else {},"height_probe_stats":art.field_height_probe_stats,"early_district":profile.early_district_active,"early_centers":early,"broad_saddles":profile.broad_saddles_active,"broad_source":profile.broad_landforms_active,"broad_posts":profile.broad_landforms_field.field.size(),"near_source":profile.near_landforms_active,"carton_adapter":CartonSurfaceArt.enabled(),"carton_actual_pbr_panels":carton_panels,"carton_bad_source_material":carton_bad,"authentic_farm_props_art":IrishAuthenticFarmProps.art_enabled(),"actual_apple_source_nodes":world.find_children("AuthenticRedAppleSource","Node3D",true,false).size(),"opening_fauna":fauna}

static func receipt(game:Node3D,_arm:String)->Dictionary:
	var flags:Dictionary={};var checks:Dictionary={}
	for key in BINDINGS:
		var id:=StringName(key);var want:bool=BINDINGS[key];var cli:Variant=ExperimentalFeatures.cli_decision(id);var runtime:=ExperimentalFeatures.runtime_requested(id)
		flags[String(id)]={"cli":cli,"runtime":runtime,"expected":want}
		checks["flag:"+String(id)]=cli==want and runtime==want
	checks["complete_registry"]=ExperimentalFeatures.definitions().size()==118
	checks["world_preview"]="--v04-world-preview" in OS.get_cmdline_user_args()
	checks["ordinary_regional_source"]=game.world.regional_profile is IrishRegionalTerrain and not game.world.regional_profile is IrishMappedTerrain
	var a:=actual_source_receipt(game.world)
	checks["actual_early_and_broad"]=a.early_district and a.broad_saddles and a.broad_source and a.broad_posts==9312 and not a.near_source
	# RegionalTerrainStream intentionally never builds the nonphysical
	# ScenicApron meshes on headless; the actual CPU source/grid is still
	# fully loaded. Native retains the stricter four actual mesh witness.
	checks["actual_layered_skyline_source"]=not a.early_energy and a.layered_skyline and a.layered_posts==52891 and a.layered_sha=="0b50a4df4ccda1042d3acd63b95399e51d8480a77437775efd96687bdeb10a64" and not a.macro and not a.exterior_habitat
	var headless:=DisplayServer.get_name()=="headless"
	checks["actual_layered_skyline_render_contract"]=a.skyline_mesh_vertices.is_empty() if headless else a.skyline_mesh_vertices.size()==4 and a.skyline_mesh_vertices.min()>0
	a["skyline_scene_display"]=DisplayServer.get_name()
	a["skyline_native_render_mesh_witness"]=not headless and a.skyline_mesh_vertices.size()==4 and a.skyline_mesh_vertices.min()>0
	checks["actual_neutral_and_turf"]=a.neutral_film and a.natural_film and absf(a.agx_white-15.)<.01 and absf(a.agx_contrast-1.32)<.01 and a.turf_shader and not a.relief
	checks["actual_bank_and_height_cache"]=a.bank_bound and not a.bank_stats.is_empty() and a.height_probe_stats.size()==2 and a.height_probe_stats.values().all(func(v):return v.fallback_queries==0)
	var centers:Dictionary={}
	for row in a.early_centers:centers[row.id]=row.delta_m
	checks["actual_early_crest_hollow"]=centers.size()==4 and centers.get("west_crest",0.)>4. and centers.get("east_meadow_hollow",0.)< -4. and centers.get("east_upper_shoulder",0.)>4. and centers.has("central_field_hollow")
	checks["actual_carton_source"]=a.carton_adapter and a.carton_actual_pbr_panels>0 and a.carton_bad_source_material==0 and a.authentic_farm_props_art
	var fauna:Dictionary=a.opening_fauna
	checks["actual_opening_fauna"]=fauna.get("source_ok",false) and fauna.get("actual_flower_roots",0)>0 and fauna.get("actual_pollinators",0)>0 and fauna.get("actual_scenic_corvids",0)>0 and fauna.get("physics_or_score_writes",-1)==0
	checks["actual_fixed_camera_space_runtime"]=game._fixed_space_cinematic_gate_enabled() and game._fixed_camera_presentation_enabled()
	return {"valid":checks.values().all(func(v):return v==true),"checks":checks,"flags":flags,"actual_source_receipt":a}
