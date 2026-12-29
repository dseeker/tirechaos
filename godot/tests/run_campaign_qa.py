#!/usr/bin/env python3
"""Offline full Godot campaign and independent-mode playtest with preserved traces.

Run from anywhere: python godot/tests/run_campaign_qa.py --out /tmp/qa --jobs 3
The default uses a fresh save directory per suite. This protects real player saves
and keeps earned progression tests honest. Headless checks do NOT prove GPU FPS
or audible playback. Use the individual native capture scripts for visual review.
"""
from pathlib import Path
import argparse
import concurrent.futures
import hashlib
import json
import os
import re
import subprocess
import sys
import time

ROOT=Path(__file__).resolve().parents[1]
# A suite name, actual script, command-line args, trace policy.
SUITES=[
 ("web_stable_ground_shadows","web_stable_ground_shadows_qa",["--web-stable-shadows"],None),
 ("web_stable_ground_shadows_fallback","web_stable_ground_shadows_qa",["--web-stable-shadows","--web-shadowmaps"],None),
 ("world_preview_profile","world_preview_profile_qa",["--v04-world-preview"],None),
 ("free_exploration_foundation","free_exploration_foundation_qa",[],None),
 ("free_exploration_layout","free_exploration_layout_qa",[],None),
 ("free_exploration_irish","free_exploration_live_qa",["--explore-stage=0","--explore-seeded-save"],None),
 ("free_exploration_preview_irish","free_exploration_live_qa",["--v04-world-preview","--explore-stage=0","--explore-seeded-save"],None),
 ("free_exploration_highland","free_exploration_live_qa",["--explore-stage=1","--explore-seeded-save","--explore-stage-picker"],None),
 ("free_exploration_preview_highland","free_exploration_live_qa",["--v04-world-preview","--explore-stage=1","--explore-seeded-save"],None),
 ("free_exploration_dolomite","free_exploration_live_qa",["--explore-stage=2","--explore-seeded-save"],None),
 ("free_exploration_preview_dolomite","free_exploration_live_qa",["--v04-world-preview","--explore-stage=2","--explore-seeded-save"],None),
 ("free_exploration_caldera","free_exploration_live_qa",["--explore-stage=3","--explore-seeded-save"],None),
 ("free_exploration_preview_caldera","free_exploration_live_qa",["--v04-world-preview","--explore-stage=3","--explore-seeded-save"],None),
 ("free_exploration_swiss","free_exploration_live_qa",["--explore-stage=4","--explore-seeded-save"],None),
 ("free_exploration_preview_swiss","free_exploration_live_qa",["--v04-world-preview","--explore-stage=4","--explore-seeded-save"],None),
 ("free_exploration_everest","free_exploration_live_qa",["--explore-stage=5","--explore-seeded-save"],None),
 ("free_exploration_preview_everest","free_exploration_live_qa",["--v04-world-preview","--explore-stage=5","--explore-seeded-save"],None),
 ("free_exploration_measured_highland","free_exploration_live_qa",["--highland-survey","--explore-stage=1","--explore-seeded-save"],None),
 ("web_ground_flecks","web_ground_flecks_qa",[],None),
 ("irish_open_geology","irish_open_geology_qa",[],None),
 ("irish_mapped_source","irish_mapped_foothills_qa",["--irish-mapped-foothills","--mapped-source-only"],None),
 ("irish_mapped_hedge_mesh","irish_mapped_hedge_mesh_qa",[],None),
 ("irish_mapped_leaf_geometry","irish_mapped_leaf_hedge_qa",[],None),
 ("irish_mapped_stage","irish_mapped_foothills_qa",["--irish-mapped-foothills","--mapped-stage-only"],None),
 ("irish_mapped_leaf_stage","irish_mapped_foothills_qa",["--irish-mapped-foothills","--mapped-hedge-leaf-hlod","--mapped-stage-only"],None),
 ("irish_mapped_natural","irish_mapped_foothills_qa",["--irish-mapped-foothills","--mapped-single-run"],"irish_mapped_terminal"),
 ("career_garage_visual","career_garage_visual_qa",[],None),
 ("career_garage_showroom","career_garage_showroom_qa",[],None),
 ("ux_initial_layout","ux_initial_layout_qa",[],None),
 ("impact_cinematic","impact_cinematic_qa",[],None),
 ("impact_cinematic_manual","impact_cinematic_qa",["--manual"],None),
 ("impact_cinematic_comfort","impact_cinematic_qa",["--comfort"],None),
 ("everest_impact_cinematic","everest_impact_cinematic_qa",[],None),
 ("everest_mastery_powers","everest_mastery_powers_qa",[],None),
 ("everest_cluster","everest_cluster_qa",[],None),
 ("everest_ghost_magnet","everest_ghost_magnet_qa",[],None),
 ("snow_contact_fx","snow_contact_fx_qa",["--capture-stage=4"],None),
 ("everest_snow_contact_fx","everest_snow_contact_fx_qa",[],None),
 ("living_world","descent_living_world",[],["--require-hero-return","--require-aerial"]),
 ("bird_motion","bird_motion_qa",[],None),
 ("animal_startle_gait","animal_startle_gait_qa",[],None),
 ("extreme","descent_extreme",[],[]),
 ("caldera_vfx","caldera_vfx_qa",[],["--allow-no-impacts"]),
 ("caldera_atmosphere_baseline","caldera_atmosphere_qa",["--caldera-radial","--baseline-caldera-atmosphere"],None),
 ("caldera_atmosphere","caldera_atmosphere_qa",["--caldera-radial"],None),
 ("regional_scenic_apron","regional_scenic_apron_qa",["--caldera-radial"],None),
 ("caldera_fullmap_material","caldera_fullmap_material_qa",["--caldera-radial","--caldera-rugged"],None),
 ("caldera_distributed_geology","caldera_distributed_geology_qa",["--caldera-radial","--caldera-rugged"],None),
 ("caldera_distributed_impact","caldera_distributed_impact_qa",["--caldera-radial","--caldera-rugged"],None),
 ("caldera_voxel_natural_visibility","caldera_voxel_natural_visibility_qa",["--caldera-radial","--bearing=271","--voxel-fallback"],None),
 ("caldera_voxel_family_layout","caldera_voxel_family_layout_qa",["--capture-stage=3","--caldera-radial","--caldera-rugged"],None),
 ("caldera_voxel_family_contact_1","caldera_voxel_family_contact_qa",["--capture-stage=3","--caldera-radial","--caldera-rugged","--variant=1"],None),
 ("caldera_voxel_family_contact_2","caldera_voxel_family_contact_qa",["--capture-stage=3","--caldera-radial","--caldera-rugged","--variant=2"],None),
 ("caldera_voxel_family_fallback_layout","caldera_voxel_family_layout_qa",["--capture-stage=3","--caldera-radial","--caldera-rugged","--voxel-fallback"],None),
 ("caldera_voxel_family_fallback_1","caldera_voxel_family_contact_qa",["--capture-stage=3","--caldera-radial","--caldera-rugged","--voxel-fallback","--variant=1"],None),
 ("caldera_voxel_family_fallback_2","caldera_voxel_family_contact_qa",["--capture-stage=3","--caldera-radial","--caldera-rugged","--voxel-fallback","--variant=2"],None),
 ("swiss_visual_coverage","swiss_visual_coverage_qa",["--swiss-survey-detail"],None),
 ("swiss_mature_spruce","swiss_mature_spruce_qa",[],None),
 ("swiss_woodland","swiss_woodland_qa",["--swiss-survey-detail"],None),
 ("swiss_open_terrain","swiss_open_terrain_qa",["--swiss-survey-detail"],None),
 ("swiss_radial_career_routes","swiss_radial_career_routes",[],"swiss_optional_routes"),
 ("swiss_physical_rest","swiss_physical_rest_qa",[],"swiss_physical_rest"),
 ("swiss_campaign_bridge","swiss_campaign_bridge",["--true-scale-swiss"],None),
 ("swiss_village_realist","swiss_village_realist_qa",["--swiss-survey-detail","--swiss-village-realist"],None),
 ("swiss_village_craft_mesh","swiss_village_craft_mesh_qa",[],None),
 ("swiss_adaptive_crag_lod","swiss_adaptive_crag_lod_qa",[],None),
 ("swiss_surface_detail","swiss_surface_detail_qa",[],None),
 ("swiss_surveyed_skyline","swiss_surveyed_skyline_qa",["--swiss-survey-detail","--swiss-surveyed-skyline"],None),
 ("swiss_exterior_survey","swiss_exterior_survey_qa",["--swiss-survey-detail","--swiss-exterior-dtm"],None),
 ("swiss_valley_art","swiss_valley_art_qa",["--swiss-survey-detail"],None),
 ("swiss_fir_foliage","swiss_fir_foliage_lod_qa",[],None),
 ("regional_lod_seams","regional_lod_seam_qa",["--dolomite-radial","--regional-dense-terrain"],None),
 ("camera_subject_visibility","camera_subject_visibility_qa",["--caldera-radial","--caldera-rugged"],None),
 ("caldera_lithofacies_map","caldera_lithofacies_qa",["--caldera-eroded","--caldera-lithofacies"],None),
 ("caldera_lava_art_map","caldera_lava_art_qa",["--caldera-eroded","--caldera-lava-art"],None),
 ("caldera_lava_refined_map","caldera_lava_art_qa",["--caldera-eroded","--caldera-lava-art","--caldera-lava-art-refined"],None),
 ("caldera_lava_motion","caldera_lava_art_motion_qa",["--caldera-eroded","--caldera-expedition-targets","--caldera-lithofacies","--caldera-lava-art","--caldera-lava-art-refined"],"caldera_lava_motion"),
 ("caldera_lava_ropy_map","caldera_lava_art_qa",["--caldera-eroded","--caldera-lava-art","--caldera-lava-art-refined","--caldera-lava-ropy"],None),
 ("caldera_lava_radiance_map","caldera_lava_art_qa",["--caldera-eroded","--caldera-lava-art","--caldera-lava-art-refined","--caldera-lava-ropy","--caldera-lava-ropy-radiance"],None),
 ("caldera_lava_radiance_motion","caldera_lava_art_motion_qa",["--caldera-eroded","--caldera-expedition-targets","--caldera-lithofacies","--caldera-lava-art","--caldera-lava-art-refined","--caldera-lava-ropy","--caldera-lava-ropy-radiance"],"caldera_lava_radiance_motion"),
 ("caldera_lava_geometry_map","caldera_lava_geometry_qa",["--caldera-eroded","--caldera-lava-art","--caldera-lava-art-refined","--caldera-lava-ropy","--caldera-lava-ropy-radiance","--caldera-lava-geometry"],None),
 ("caldera_lava_geometry_motion","caldera_lava_art_motion_qa",["--caldera-eroded","--caldera-expedition-targets","--caldera-lithofacies","--caldera-lava-art","--caldera-lava-art-refined","--caldera-lava-ropy","--caldera-lava-ropy-radiance","--caldera-lava-geometry"],"caldera_lava_geometry_motion"),
 ("caldera_lithofacies_motion","caldera_lithofacies_motion_qa",["--caldera-eroded","--caldera-expedition-targets","--caldera-lithofacies"],"caldera_lithofacies_motion"),
 ("caldera_expedition_layout","caldera_expedition_layout_qa",["--caldera-eroded","--caldera-expedition-targets"],None),
 ("caldera_expedition_baseline","caldera_expedition_layout_qa",["--caldera-eroded"],None),
 ("caldera_expedition_career","caldera_expedition_career_qa",["--caldera-eroded","--caldera-expedition-targets"],"caldera_expedition"),
 ("caldera_eroded_geometry","caldera_eroded_geometry_qa",["--caldera-eroded"],None),
 ("kilauea_survey_field","kilauea_survey_field_qa",["--kilauea-survey"],None),
 ("kilauea_basin_field","kilauea_basin_field_qa",["--kilauea-survey","--kilauea-basin-heat"],None),
 ("kilauea_survey_stage","kilauea_survey_stage_qa",["--kilauea-survey","--kilauea-shots=16","--low-quality"],None),
 ("kilauea_survey_basin_natural","kilauea_survey_stage_qa",["--kilauea-survey","--kilauea-basalt","--kilauea-basin-heat","--require-heat","--kilauea-shots=16","--low-quality"],None),
 ("highland_light_normal_field","highland_light_normal_field_qa",["--highland-light-normal-field"],None),
 ("highland_survey_source","highland_survey_source_qa",["--highland-survey"],None),
 ("highland_survey_stage","highland_survey_stage_qa",["--highland-survey"],None),
 ("highland_survey_natural","highland_survey_natural_qa",["--highland-survey"],"highland_natural"),
 ("highland_survey_habitat_cpu","highland_survey_habitat_cpu_qa",["--highland-survey","--highland-survey-habitat"],None),
 ("highland_survey_ecology_models","highland_survey_ecology_models_qa",[],None),
 ("highland_survey_exterior_field","highland_survey_exterior_field_qa",[],None),
 ("highland_survey_exterior_mesh","highland_survey_exterior_mesh_qa",[],None),
 ("highland_survey_halo_field","highland_survey_halo_field_qa",[],None),
 ("highland_survey_halo_mesh","highland_survey_halo_mesh_qa",[],None),
 ("highland_survey_habitat_stage","highland_survey_habitat_stage_qa",["--highland-survey","--highland-survey-habitat","--highland-survey-exterior"],None),
 ("highland_survey_halo_stage","highland_survey_habitat_stage_qa",["--highland-survey","--highland-survey-habitat","--highland-survey-exterior","--highland-survey-halo"],None),
 ("regional_landcover_art","regional_landcover_art_qa",["--regional-landcover-art"],None),
 ("regional_upland_landscape","regional_upland_landscape_qa",["--irish-scale","--highland-scale","--regional-landcover-art"],None),
 ("regional_upland_material","regional_upland_material_qa",["--irish-scale","--regional-landcover-art"],None),
 ("regional_upland_mature","regional_upland_mature_qa",["--irish-scale","--highland-scale","--regional-landcover-art","--regional-horizon-art","--highland-light-normal-field"],None),
 ("regional_ground_ecology_web","regional_ground_ecology_qa",["--irish-scale","--highland-scale","--regional-landcover-art","--regional-horizon-art","--regional-ground-ecology","--regional-woodland-groves"],None),
 ("regional_ground_ecology_desktop","regional_ground_ecology_qa",["--irish-scale","--highland-scale","--regional-landcover-art","--regional-horizon-art","--regional-ground-ecology","--regional-woodland-groves"],None),
 ("regional_upland_grove","regional_upland_grove_qa",["--irish-scale","--highland-scale","--regional-landcover-art","--regional-horizon-art","--regional-woodland-groves"],None),
 ("regional_upland_grove_baseline","regional_upland_grove_qa",["--irish-scale","--highland-scale","--regional-landcover-art","--regional-horizon-art"],None),
 ("regional_upland_canopy","regional_upland_canopy_qa",["--irish-scale","--highland-scale","--regional-landcover-art"],None),
 ("dolomite_survey_source","dolomite_survey_source_qa",["--dolomite-survey"],None),
 ("dolomite_geographic_profile","dolomite_geographic_profile_qa",["--dolomite-geographic-native"],None),
 ("dolomite_geographic_horizon","dolomite_geographic_horizon_qa",["--dolomite-survey","--dolomite-survey-geographic-horizon"],None),
 ("dolomite_geographic_landcover","dolomite_geographic_landcover_qa",["--dolomite-survey-geographic-horizon","--dolomite-survey-geographic-landcover"],None),
 ("dolomite_geographic_landcover_fallback","dolomite_geographic_landcover_qa",["--dolomite-survey-geographic-horizon"],None),
 ("dolomite_survey_habitat","dolomite_survey_habitat_qa",["--dolomite-survey","--dolomite-survey-art"],None),
 ("dolomite_mapped_plateau","dolomite_mapped_plateau_qa",["--dolomite-survey","--dolomite-survey-art","--dolomite-survey-mapped-plateau"],None),
 ("dolomite_mapped_plateau_stage","dolomite_survey_habitat_qa",["--dolomite-survey","--dolomite-survey-art","--dolomite-survey-mapped-plateau","--dolomite-survey-forest-density"],None),
 ("dolomite_survey_impact","dolomite_survey_impact_qa",["--dolomite-survey","--dolomite-survey-art"],None),
 ("dolomite_survey_cliff","dolomite_survey_cliff_qa",["--dolomite-survey","--dolomite-survey-art","--dolomite-survey-cliffs"],None),
 ("dolomite_survey_native_ortho","dolomite_survey_native_ortho_qa",["--dolomite-survey","--dolomite-survey-art","--dolomite-survey-cliffs","--dolomite-survey-fractures","--dolomite-survey-native-ortho"],None),
 ("dolomite_survey_natural_career","dolomite_survey_natural_career_qa",["--dolomite-survey","--dolomite-survey-art"],None),
 ("dolomite_survey_dense_forest","dolomite_survey_dense_forest_qa",["--dolomite-survey","--dolomite-survey-art","--dolomite-survey-cliffs","--dolomite-survey-forest-density"],None),
 ("dolomite_survey_dense_natural_career","dolomite_survey_natural_career_qa",["--dolomite-survey","--dolomite-survey-art","--dolomite-survey-cliffs","--dolomite-survey-fractures","--dolomite-survey-native-ortho","--dolomite-survey-forest-density"],None),
 ("dolomite_strata_geometry","dolomite_strata_geometry_qa",["--dolomite-radial","--regional-dense-terrain","--dolomite-alpine-art","--dolomite-strata"],None),
 ("dolomite_strata_landscape","dolomite_alpine_landscape_qa",["--dolomite-radial","--regional-dense-terrain","--dolomite-alpine-art","--dolomite-strata"],None),
 ("dolomite_strata_visuals","dolomite_visuals_qa",["--dolomite-radial","--regional-dense-terrain","--dolomite-alpine-art","--dolomite-strata"],None),
 ("dolomite_alpine_landscape","dolomite_alpine_landscape_qa",["--dolomite-radial","--regional-dense-terrain","--dolomite-alpine-art"],None),
 ("dolomite_alpine_rock_impact","dolomite_alpine_impact_qa",["--dolomite-radial","--regional-dense-terrain","--dolomite-alpine-art"],None),
 ("dolomite_alpine_wood_impact","dolomite_alpine_impact_qa",["--dolomite-radial","--regional-dense-terrain","--dolomite-alpine-art","--wood"],None),
 ("dolomite_visuals_baseline","dolomite_visuals_qa",["--dolomite-radial","--baseline-dolomite-visuals"],None),
 ("dolomite_visuals","dolomite_visuals_qa",["--dolomite-radial"],None),
 ("campaign","descent_campaign",[],["--require-hero-return","--require-unlocks"]),
 ("campaign_content","descent_campaign_content",[],["--allow-no-impacts"]),
 ("route_ring_collectibles","route_ring_qa",[],None),
 ("geographic_route_rings","geographic_route_ring_qa",[],None),
 ("geographic_foley","geographic_foley_qa",[],None),
 ("regional_trail_height","regional_trail_height_qa",[],None),
 ("everest_survey_relief","everest_survey_relief_qa",["--everest-survey-relief"],None),
 # Isolated engine proof supplements, never substitutes for whole-scene QA.
 ("career_livery_progress","career_livery_progress_qa",[],None),
 ("tire_livery_catalog","tire_livery_catalog_qa",[],None),
 ("tire_fittings_catalog","tire_fittings_qa",[],None),
 ("career_customization_ui","career_customization_ui_qa",[],None),
 ("career_fitting_physics","career_fitting_physics_qa",[],None),
 ("career_movable_prop","career_movable_prop_qa",[],None),
 ("regional_whimsical_targets","whimsical_target_qa",["--whimsical-targets"],None),
 ("golf_timing_hud","golf_timing_hud_qa",[],None),
 ("golf_heading_recovery","golf_heading_recovery_qa",[],"advanced_trials"),
 ("standalone_mode_tire_selection","selectable_mode_tires_qa",[],None),
 ("standalone_mode_tire_records","mode_tire_record_qa",[],None),
 ("standalone_mode_timing_integration","mode_timing_integration_qa",[],None),
 ("standalone_mode_intentional_aim","minigame_manual_defaults_qa",[],None),
 ("standalone_short_course_progression","manual_short_courses_progression_qa",[],None),
 ("ring_eight_stage_progression","manual_ring_progression_qa",[],None),
 ("ring_late_stage_solvability","ring_late_solvability_qa",[],None),
 ("minigame_viewport_pointer_launch","minigame_pointer_launch_qa",[],None),
 ("career_moving_crate_studs","career_moving_crate_studs_qa",[],None),
 ("moving_crate_camera","moving_crate_camera_qa",["--career-moving-props","--trace-stride=4"],None),
 ("impact_whole_tire_framing","impact_whole_tire_framing_qa",["--career-moving-props","--trace-stride=4"],None),
 ("storm_height_cache","storm_height_cache_qa",[],None),
 ("storm_supported_rest","storm_supported_rest_qa",[],None),
 ("avalanche_summit_probe","avalanche_summit_probe",["--avalanche-summit-run"],None),
 ("avalanche_summit_full","avalanche_summit_qa",["--avalanche-summit-run"],None),
 ("playtest","descent_playtest",[],["--require-hero-return"]),
 ("open_world","descent_open_world",[],["--allow-no-impacts"]),
 ("route_sweep","descent_route_sweep",[],["--allow-no-impacts"]),
 ("transitions","descent_transitions",[],["--allow-empty-session"]),
 ("controls","descent_controls",[],["--allow-no-impacts"]),
 ("audio_mix","descent_audio_mix",[],["--allow-empty-session"]),
 ("carcass","descent_carcass",[],["--allow-no-impacts"]),
 ("deformation","descent_deformation",[],["--allow-no-impacts"]),
 ("hero_tire","descent_hero_tire",[],["--allow-no-impacts"]),
 ("garage","descent_garage",[],["--allow-no-impacts"]),
 ("wildlife_ragdoll","descent_wildlife_ragdoll",[],["--allow-no-impacts"]),
 ("wildlife_momentum","descent_wildlife_momentum",[],["--allow-no-impacts"]),
 ("irish_wildlife","descent_irish_wildlife",[],None),
 ("irish_farm","descent_farm_props",[],"farm"),
 ("alpine_water","descent_alpine_water",[],[]),
 ("cinematic_lenses","descent_cinematic_lenses",[],["--allow-no-impacts"]),
 ("cinema_optics","cinema_optics_qa",[],None),
 ("cinema_mode_policy","cinema_optics_modes_policy_qa",[],None),
 ("film_camera_policy","film_camera_policy_qa",[],None),
 ("ground_eye_camera","ground_eye_camera_qa",[],None),
 ("ready_camera_aim_sweep","ready_camera_aim_sweep_qa",[],None),
 ("skate_physical_ramp","skate_physical_ramp_qa",[],None),
 ("skate_modes","skate_modes_qa",[],None),
 ("irish_director","descent_irish_director",[],None),
 ("persistence","descent_persistence",[],["--allow-no-impacts"]),
 ("compact_target_contract","compact_target_contract_probe",[],None),
 ("outdoor_art","descent_outdoor_art",[],None),
 ("regional_art","descent_regional_art",[],None),
 ("elevation_reference","descent_elevation_reference",[],None),
 ("player_settings","player_settings_qa",[],None),
 ("ui_symbol_fallback","ui_symbol_fallback_qa",[],None),
 ("desktop_quality","desktop_quality_qa",[],None),
 ("surveyed_daylight_quality","surveyed_daylight_quality_qa",["--surveyed-cinema-lighting"],None),
 ("ordinary_outdoor_budget_resource","ordinary_outdoor_budget_resource_qa",[],None),
 ("ordinary_outdoor_world","ordinary_outdoor_world_qa",[],None),
 ("standalone_lighting_baseline","standalone_lighting_qa",[],None),
 ("standalone_lighting_candidate","standalone_lighting_qa",["--standalone-daylight-lighting"],None),
 ("photogrammetry_detail","photogrammetry_detail_qa",[],None),
 ("photogrammetry_geo_targets","photogrammetry_geo_targets_qa",["--photogrammetry-detail"],None),
 ("photogrammetry_geo_targets_baseline","photogrammetry_geo_targets_qa",[],None),
 ("swiss_photo_macro","swiss_photo_macro_qa",["--swiss-photo-macro"],None),
 ("outdoor_atmosphere_baseline","outdoor_atmosphere_pilot_qa",[],None),
 ("outdoor_atmosphere_clouds","outdoor_atmosphere_pilot_qa",["--sky-setting=2"],None),
 ("gpu_capture","gpu_capture_qa",[],None),
 ("mode_hub","mode_hub_qa",[],["--allow-empty-session"]),
 ("premium_mode_hub","premium_mode_hub_qa",[],None),
 ("universal_navigation","universal_mode_navigation_qa",[],None),
 ("navigation_focus","navigation_focus_qa",[],None),
 ("scenery_physics","scenery_physics_qa",[],None),
 ("web_mesh_budget","web_mesh_budget_qa",[],None),
 ("formation_modes","formation_modes_qa",[],None),
 ("avalanche_camera","avalanche_camera_qa",[],None),
 ("avalanche_hud","avalanche_hud_qa",[],None),
 ("career_progress","career_progress_qa",[],None),
 ("career_score_guard","career_score_guard_qa",[],None),
 ("career_static_duplicate_score","career_static_duplicate_score_qa",[],None),
 ("geographic_score_retention","geographic_score_retention_qa",[],None),
 ("career_catalog_physics","career_catalog_physics_qa",[],None),
 ("swiss_foundation","swiss_foundation_qa",[],None),
 ("career_tire_scale","career_tire_scale_qa",[],None),
 ("career_runtime","career_runtime_qa",[],None),
 ("developer_sandbox_state","developer_sandbox_state_qa",[],None),
 ("developer_sandbox_runtime","developer_sandbox_runtime_qa",[],None),
 ("developer_sandbox_flow","developer_sandbox_flow_qa",[],None),
 ("developer_sandbox_wip_features","developer_sandbox_wip_features_qa",[],None),
 ("career_default_launch","career_default_launch_qa",[],None),
 ("career_wildlife_visibility","career_wildlife_visibility_qa",[],"career_wildlife"),
 ("career_persistent_wildlife","career_persistent_wildlife_qa",[],"persistent_wildlife"),
 ("career_light_carton","career_light_carton_qa",[],None),
 ("tire_terrain_fx","tire_terrain_fx_qa",[],"terrain_fx"),
 ("career_hit_runtime","career_hit_runtime_qa",[],None),
 ("physical_rest","physical_rest_qa",[],["--allow-no-impacts"]),
 ("terminal_telemetry_legacy","terminal_telemetry_qa",[],"terminal_telemetry"),
 ("terminal_telemetry_regional","terminal_telemetry_qa",["--irish-scale","--regional-dense-terrain"],"terminal_telemetry"),
 ("terminal_telemetry_caldera","terminal_telemetry_qa",["--terminal-caldera","--caldera-eroded"],"terminal_telemetry"),
 ("career_mastery_runtime","career_mastery_runtime_qa",[],"career_mastery"),
 ("career_giant_impact","career_giant_impact_qa",[],None),
 ("career_tire_art","career_tire_art_qa",[],None),
 ("everest_true_scale","everest_true_scale_qa",[],None),
 ("everest_material_coverage","everest_material_coverage_qa",[],None),
 ("everest_nextgen_stage","everest_nextgen_stage_qa",[],None),
 ("everest_launch_ui","everest_launch_ui_qa",["--everest-ui-fixture"],None),
 ("everest_campaign_bridge","everest_campaign_bridge",["--true-scale-everest"],None),
 ("everest_snow","everest_snow_qa",[],None),
 ("everest_director","everest_scale_director",[],None),
 ("storm100","avalanche_qa",["--storm-count=100","--storm-pattern=1"],"avalanche"),
 ("storm_legacy100","avalanche_qa",["--storm-count=100","--storm-pattern=1","--storm-legacy-rest"],"avalanche"),
 ("stormwave","avalanche_qa",["--storm-count=100","--storm-pattern=0"],"avalanche"),
 ("storm300","avalanche_qa",["--storm-count=300","--storm-pattern=2"],"avalanche"),
 ("storm500","avalanche_qa",["--storm-count=500","--storm-pattern=1"],"avalanche"),
 ("storm_urban","avalanche_regions_qa",["--storm-map=1","--storm-count=100","--storm-pattern=1"],"avalanche"),
 ("storm_mountain","avalanche_regions_qa",["--storm-map=2","--storm-count=100","--storm-pattern=1"],"avalanche"),
 ("storm_beach","avalanche_regions_qa",["--storm-map=3","--storm-count=100","--storm-pattern=3"],"avalanche"),
 ("storm_cosmic","avalanche_regions_qa",["--storm-map=4","--storm-count=100","--storm-pattern=2"],"avalanche"),
 ("storm_records","avalanche_records_qa",[],"avalanche"),
 ("avalanche_tire_selector","avalanche_tire_selector_qa",["--dev-all-tires"],None),
 ("trials","tire_trials",[],"trials"),
 ("advanced_trials","advanced_trials",[],"advanced_trials"),
 ("compact_trial_hud_layout","compact_trial_hud_layout_qa",[],None),
 ("long_trials","long_trials_course_qa",[],"advanced_trials"),
 ("creator","chaos_creator",[],"creator"),
 ("creator_editor_reachability","creator_editor_reachability_qa",[],None),
 ("industrial_course","industrial_course_qa",["--trace-stride=60"],"industrial_course"),
 ("industrial_art","industrial_art_qa",[],"industrial_art"),
 ("industrial_reference_kit","industrial_reference_kit_unit",[],None),
 ("industrial_reference_art","industrial_reference_art_qa",["--industrial-reference-art"],None),
 ("industrial_reference_natural","industrial_course_qa",["--trace-stride=60","--industrial-reference-art"],"industrial_course"),
 ("lab_smoke","smoke",[],None),
 # Append new correctness witnesses so every original round-robin assignment
 # and its execution order remain identical. Put the longer actual mapped
 # camera case on shard 3, not the previously slowest shard 2.
 ("garage_route_context","garage_route_context_qa",[],None),
 ("normal_camera_near_collinear","normal_camera_near_collinear_qa",["--capture-stage=0","--irish-mapped-foothills","--regional-ground-ecology","--trace-stride=1"],None),
 ("navigation_input_interruption","navigation_input_interruption_probe",[],None),
 # Exact optional controller + Garage composition witness arms. Append only;
 # the existing 276 suite tuples, order, sharding, trace policies and budgets
 # stay byte-identical. Old-defect lifecycle source audit belongs to history.
 ("review_controller_modes_active","controller_menu_navigation_audit",["--controller-menu-review"],None),
 ("review_controller_modes_default","controller_menu_navigation_audit",["--audit-original"],None),
 ("review_controller_modes_negative","controller_menu_navigation_audit",["--controller-menu-review","--no-controller-menu-review","--audit-original"],None),
 ("review_controller_nested_active","controller_menu_nested_qa",["--controller-menu-review"],None),
 ("review_controller_nested_default","controller_menu_nested_qa",["--audit-original"],None),
 ("review_controller_nested_negative","controller_menu_nested_qa",["--controller-menu-review","--no-controller-menu-review","--audit-original"],None),
 ("review_controller_launch_active","controller_interrupted_launch_qa",["--controller-menu-review"],None),
 ("review_controller_launch_default","controller_interrupted_launch_qa",[],None),
 ("review_controller_launch_negative","controller_interrupted_launch_qa",["--controller-menu-review","--no-controller-menu-review"],None),
 ("review_controller_lifecycle_active","controller_menu_lifecycle_qa",["--controller-menu-review"],None),
 ("review_controller_lifecycle_default","controller_menu_lifecycle_qa",[],None),
 ("review_controller_lifecycle_negative","controller_menu_lifecycle_qa",["--controller-menu-review","--no-controller-menu-review"],None),
 ("review_controller_explore_active","controller_explore_menu_qa",["--controller-menu-review"],None),
 ("review_controller_explore_negative","controller_explore_menu_qa",["--controller-menu-review","--no-controller-menu-review","--audit-original"],None),
 ("review_composition_active","garage_detail_controller_composition_qa",["--controller-menu-review"],None),
 ("review_composition_default","garage_detail_controller_composition_qa",[],None),
 ("review_composition_negative_central","garage_detail_controller_composition_qa",["--controller-menu-review","--no-controller-menu-review"],None),
 ("review_composition_negative_detail_active","garage_detail_controller_composition_qa",["--controller-menu-review","--no-garage-detail-view-review"],None),
 ("review_composition_negative_detail_default","garage_detail_controller_composition_qa",["--no-garage-detail-view-review"],None),
 ("review_composition_active_1600","garage_detail_controller_composition_qa",["--controller-menu-review","--dimensions=1600x900"],None),
 ("review_composition_default_1600","garage_detail_controller_composition_qa",["--dimensions=1600x900"],None),
 ("review_detail_independent_original_ui","garage_detail_view_ui_qa",[],None),
 ("review_detail_independent_original_ui_negative","garage_detail_view_ui_qa",["--no-garage-detail-view-review"],None),
 ("review_geometry_active","garage_detail_studio_geometry_qa",["--controller-menu-review"],None),
 ("review_fitting_support_active","garage_fitting_actual_support_qa",["--controller-menu-review"],None),
 ("review_fitting_metadata_active","garage_fitting_preview_metadata_qa",["--controller-menu-review"],None),
 ("review_composition_route_active","garage_route_context_qa",["--controller-menu-review"],None),
 ("review_composition_route_default","garage_route_context_qa",[],None),
 ("review_composition_route_negative","garage_route_context_qa",["--controller-menu-review","--no-controller-menu-review"],None),
 ("review_composition_hud_active","navigation_input_interruption_probe",["--controller-menu-review"],None),
 ("review_composition_hud_default","navigation_input_interruption_probe",[],None),
 ("review_composition_hud_negative","navigation_input_interruption_probe",["--controller-menu-review","--no-controller-menu-review"],None),
]
# The manifest covers every registered argument and trace-validation policy.
# A CI shard is always a subset of this same exact registry, never a hand-
# curated list of suites. Round-robin disperses adjacent heavy terrain tests.
SUMMARY_SCHEMA=2
# New suites use their independently verified plain actual headless command,
# not the ordinary capture/low-quality/trace/fixed simulation test path.
REVIEW_EXACT_HEADLESS={
 "review_controller_modes_active":168,
 "review_controller_modes_default":168,
 "review_controller_modes_negative":168,
 "review_controller_nested_active":31,
 "review_controller_nested_default":30,
 "review_controller_nested_negative":30,
 "review_controller_launch_active":20,
 "review_controller_launch_default":20,
 "review_controller_launch_negative":20,
 "review_controller_lifecycle_active":18,
 "review_controller_lifecycle_default":4,
 "review_controller_lifecycle_negative":4,
 "review_controller_explore_active":10,
 "review_controller_explore_negative":10,
 "review_composition_active":32,
 "review_composition_default":30,
 "review_composition_negative_central":30,
 "review_composition_negative_detail_active":5,
 "review_composition_negative_detail_default":5,
 "review_composition_active_1600":32,
 "review_composition_default_1600":30,
 "review_detail_independent_original_ui":23,
 "review_detail_independent_original_ui_negative":4,
 "review_geometry_active":675,
 "review_fitting_support_active":106,
 "review_fitting_metadata_active":60,
 "review_composition_route_active":48,
 "review_composition_route_default":48,
 "review_composition_route_negative":48,
 "review_composition_hud_active":51,
 "review_composition_hud_default":51,
 "review_composition_hud_negative":51,
}

def registry_digest():
    return hashlib.sha256(json.dumps(SUITES,separators=(",",":"),sort_keys=True).encode()).hexdigest()

def select_suites(only=None,shard=None):
    names=[s[0] for s in SUITES]
    if not names or len(set(names))!=len(names):
        raise ValueError("Empty suite registry or duplicate suite name")
    if only is not None and shard is not None:
        raise ValueError("Select either --only or --shard, not both")
    if only is not None:
        if not only or len(set(only))!=len(only) or set(only)-set(names):
            raise ValueError("Unknown or duplicate QA suite")
        return [s for s in SUITES if s[0] in only]
    if shard is not None:
        index,count=shard
        if not 1<=index<=count<=len(SUITES):
            raise ValueError("Shard must use INDEX/COUNT, 1 <= INDEX <= COUNT <= suite count")
        return SUITES[index-1::count]
    return SUITES.copy()

def parse_shard(value):
    match=re.fullmatch(r"([1-9][0-9]*)/([1-9][0-9]*)",value)
    if not match:
        raise argparse.ArgumentTypeError("expected 1-based INDEX/COUNT")
    index,count=map(int,match.groups())
    try:
        select_suites(shard=(index,count))
    except ValueError as error:
        raise argparse.ArgumentTypeError(str(error)) from error
    return index,count

def source_commit():
    # A local source ZIP can still run QA; only CI aggregation requires a
    # real checkout commit. Never treat GITHUB_SHA as observed HEAD.
    try:
        return subprocess.check_output(["git","-C",str(ROOT),"rev-parse","HEAD"],text=True,stderr=subprocess.DEVNULL).strip()
    except (OSError,subprocess.CalledProcessError):
        return None

def count_assertions(logtext):
    # Some scripts emit a final tally; others emit a PASS witness for every
    # assertion. A test that accidentally exits zero with a FAIL witness
    # must fail the gate, not earn credit for the other PASS lines.
    if re.search(r"^FAIL(?:[ :]|$)",logtext,re.M):
        raise RuntimeError("explicit failed assertion in test output")
    tally=re.findall(r"(\d+) assertions?, (\d+) failures?",logtext,re.I)
    assertions=int(tally[-1][0]) if tally else len(re.findall(r"^PASS ",logtext,re.M))
    if not assertions:
        raise RuntimeError("no test assertions")
    if tally and int(tally[-1][1])!=0:
        raise RuntimeError("test tally reports failed assertions")
    return assertions

def validate_normal_camera_warning_gate(logtext,assertions):
    # The original candidate's legitimate camera fixture could pass 11
    # state assertions while emitting thousands of engine rotation warnings.
    # Require the actual narrow correction witness and no invalid axis.
    if "must be normalized" in logtext:
        raise RuntimeError("actual normal camera emitted an invalid rotation-axis warning")
    if assertions<12:
        raise RuntimeError("actual corrected normal-camera witness incomplete")

def run_logged(command,path,timeout,env=None):
    with path.open("w",encoding="utf-8") as file:
        result=subprocess.run(command,cwd=ROOT,env=env,stdout=file,stderr=subprocess.STDOUT,timeout=timeout)
    if result.returncode:
        raise RuntimeError(f"exit {result.returncode}: {path}")
    body=path.read_text(encoding="utf-8",errors="replace")
    if any(error in body for error in ("SCRIPT ERROR:","SHADER ERROR:","Shader compilation failed","Parse Error:")):
        raise RuntimeError(f"engine error: {path}")
    return body
def validate_creator(trace):
    rows=[json.loads(line) for line in trace.read_text().splitlines() if line.strip()]
    assert rows[0]["event"]=="session_start" and rows[-1]["event"]=="session_end"
    assert all(r["seq"]==i for i,r in enumerate(rows,1))
    by_kind={}
    for row in rows:
        kind=row["event"]
        by_kind[kind]=by_kind.get(kind,0)+1
    assert by_kind.get("sandbox_launch",0)==by_kind.get("sandbox_result",0)>0
    assert by_kind.get("sandbox_contact",0)>0
    return json.dumps(by_kind,indent=2)
def run_suite(suite,args,out):
    name,script,extra,policy=suite
    env=os.environ.copy()
    env["XDG_DATA_HOME"]=str(out/"isolated-saves"/name)
    trace=out/f"{name}.jsonl"
    log=out/f"{name}.log"
    impact_cadence=name in ("moving_crate_camera","impact_whole_tire_framing","ux_initial_layout")
    cmd=[args.godot,"--headless","--path",str(ROOT),"--fixed-fps","60" if impact_cadence else "120","--script",f"tests/{script}.gd","--","--low-quality",f"--trace={trace}",*extra]
    # The sandbox flow and ordinary standalone records verify actual saved profiles.
    if name not in ("persistence","developer_sandbox_flow","standalone_mode_tire_records","advanced_trials","world_preview_profile","irish_mapped_stage","irish_mapped_leaf_stage","irish_mapped_natural","garage_route_context"): cmd.append("--capture-mode")
    if name in ("regional_ground_ecology_desktop","garage_route_context","navigation_input_interruption") or impact_cadence: cmd.remove("--low-quality")
    if name in REVIEW_EXACT_HEADLESS:
        cmd=[args.godot,"--headless","--path",str(ROOT),"--script",f"tests/{script}.gd","--",*extra]
        env["XDG_CONFIG_HOME"]=str(out/"isolated-config"/name)
        runtime=out/"isolated-runtime"/name; runtime.mkdir(parents=True,exist_ok=True,mode=0o700)
        env["XDG_RUNTIME_DIR"]=str(runtime)
    start=time.monotonic()
    try:
        # The surveyed natural-career gate can require ten independent
        # physically settled launches (~894 simulated seconds observed).
        # Allow slower shared CI hosts to finish that same unmodified gate.
        # All other suites retain their existing requested wall budget.
        # Both complete natural geographic campaigns can legitimately take over six wall-clock minutes on shared CI runners.
        suite_timeout=max(args.timeout,720) if name in ("dolomite_survey_natural_career","dolomite_survey_dense_natural_career") else args.timeout
        # Mapped Irish has a documented ~717 s natural terminal; two shared CI
        # runners reached only ~697–700 simulated seconds in 360 wall seconds.
        # Preserve the actual release, 900 s physics bound, and terminal trace
        # assertions; allow the same natural simulation enough wall time.
        if name=="irish_mapped_natural": suite_timeout=max(args.timeout,600)
        logtext=run_logged(cmd,log,suite_timeout,env)
        traces=sorted(out.glob(f"{name}*.jsonl"))
        # Prefix match should not include e.g. storm100 artifacts from other scripts.
        traces=[x for x in traces if x.name==trace.name or x.name.startswith(name+".session")]
        if policy is not None and not traces: raise RuntimeError(f"missing trace: {trace}")
        count=0
        if name=="career_static_duplicate_score":
            run_logged([sys.executable,"tests/validate_rested_score_guard.py",str(log)],out/f"{name}-rested-pb.validation",60)
            count+=1
        if name=="industrial_reference_art":
            oldenv=env.copy();oldenv["XDG_DATA_HOME"]=str(out/"isolated-saves"/(name+"-baseline"))
            oldtrace=out/f"{name}-baseline.jsonl";oldlog=out/f"{name}-baseline.log"
            oldcmd=[f"--trace={oldtrace}" if arg==f"--trace={trace}" else arg for arg in cmd if arg!="--industrial-reference-art"]
            oldtext=run_logged(oldcmd,oldlog,args.timeout,oldenv)
            def physical_witness(body):
                matches=[line.removeprefix("INDUSTRIAL REFERENCE PHYSICS ") for line in body.splitlines() if line.startswith("INDUSTRIAL REFERENCE PHYSICS ")]
                assert len(matches)==1,"Missing genuine authored physical witness"
                return json.loads(matches[0])
            assert physical_witness(logtext)==physical_witness(oldtext),"Industrial reference visual pilot changed authored physical geometry or target placements"
            trace.with_suffix(".validation").write_text("PASS exact independent actual baseline and candidate physical geometry/target hashes\n")
            count+=1
        if isinstance(policy,list):
            for i,t in enumerate(traces):
                flags=policy if i==0 else ["--allow-empty-session"]
                run_logged([sys.executable,"tests/validate_descent_trace.py",str(t),*flags],t.with_suffix(".validation"),60)
                count+=1
            if name=="alpine_water":
                run_logged([sys.executable,"tests/validate_alpine_water.py",str(trace),"--require-natural-finish"],out/"alpine-water-specific.validation",60)
                count+=1
            elif name=="physical_rest":
                run_logged([sys.executable,"tests/validate_physical_rest.py",str(trace)],out/"physical-rest-specific.validation",60)
                count+=1
            elif name=="wildlife_momentum":
                run_logged([sys.executable,"tests/validate_wildlife_momentum.py",str(trace),"--minimum","5"],out/"wildlife-momentum-specific.validation",60)
                count+=1
            elif name=="cinematic_lenses":
                run_logged([sys.executable,"tests/validate_cinematic_lenses.py",str(trace),"--require-profiles"],out/"cinematic-lenses-specific.validation",60)
                count+=1
            elif name in {"campaign","campaign_content"}:
                flags=["--feature-probe"] if name=="campaign_content" else []
                run_logged([sys.executable,"tests/validate_campaign_content.py",str(trace),*flags],out/f"{name}-mission-specific.validation",60)
                count+=1
        elif policy=="caldera_lithofacies_motion":
            oldenv=env.copy();oldenv["XDG_DATA_HOME"]=str(out/"isolated-saves"/(name+"-baseline"))
            oldtrace=out/f"{name}-baseline.jsonl";oldlog=out/f"{name}-baseline.log"
            oldcmd=[f"--trace={oldtrace}" if arg==f"--trace={trace}" else arg for arg in cmd if arg!="--caldera-lithofacies"]
            oldtext=run_logged(oldcmd,oldlog,args.timeout,oldenv)
            def witness(body):
                lines=[line.removeprefix("LITHOFACIES_MOTION ") for line in body.splitlines() if line.startswith("LITHOFACIES_MOTION ")]
                assert len(lines)==1, "Missing genuine terminal witness"
                return json.loads(lines[0])
            assert witness(logtext)==witness(oldtext), "Physical terminal outcome changed with visual-only option"
            trace.with_suffix(".validation").write_text("PASS exact independent baseline and candidate physical terminal witnesses\n")
            count+=1
        elif policy=="caldera_lava_geometry_motion":
            oldenv=env.copy();oldenv["XDG_DATA_HOME"]=str(out/"isolated-saves"/(name+"-radiance-only"))
            oldtrace=out/f"{name}-radiance-only.jsonl";oldlog=out/f"{name}-radiance-only.log"
            oldcmd=[f"--trace={oldtrace}" if arg==f"--trace={trace}" else arg for arg in cmd if arg!="--caldera-lava-geometry"]
            oldtext=run_logged(oldcmd,oldlog,args.timeout,oldenv)
            def witness(body,prefix):
                lines=[line.removeprefix(prefix) for line in body.splitlines() if line.startswith(prefix)]
                assert len(lines)==1, "Missing genuine lava witness: "+prefix
                return json.loads(lines[0])
            assert witness(logtext,"LAVA_ART_PHYSICAL ")==witness(oldtext,"LAVA_ART_PHYSICAL "), "Shallow visual geometry changed real physical/thermal terminal"
            assert witness(logtext,"LAVA_ART_VFX ")==witness(oldtext,"LAVA_ART_VFX "), "Unexpected original VFX cadence change"
            trace.with_suffix(".validation").write_text("PASS exact visual geometry and prior radiance physical/thermal and original VFX witnesses\n")
            count+=1
        elif policy in ("caldera_lava_motion","caldera_lava_radiance_motion"):
            witnesses=[];cosmetics=[]
            def one_witness(body,prefix):
                lines=[line.removeprefix(prefix) for line in body.splitlines() if line.startswith(prefix)]
                assert len(lines)==1, "Missing genuine lava witness: "+prefix
                return json.loads(lines[0])
            extra={"--caldera-lava-ropy","--caldera-lava-ropy-radiance"} if policy=="caldera_lava_radiance_motion" else set()
            variants=[("baseline",{"--caldera-lava-art","--caldera-lava-art-refined"}|extra),("first",{"--caldera-lava-art-refined"}|extra)]
            if extra:
                variants.extend([("refined",extra),("ropy",{"--caldera-lava-ropy-radiance"})])
            for label,remove in variants:
                variant_env=env.copy();variant_env["XDG_DATA_HOME"]=str(out/"isolated-saves"/(name+"-"+label))
                variant_trace=out/f"{name}-{label}.jsonl";variant_log=out/f"{name}-{label}.log"
                variant_cmd=[f"--trace={variant_trace}" if arg==f"--trace={trace}" else arg for arg in cmd if arg not in remove]
                variant_text=run_logged(variant_cmd,variant_log,args.timeout,variant_env)
                witnesses.append(one_witness(variant_text,"LAVA_ART_PHYSICAL "));cosmetics.append(one_witness(variant_text,"LAVA_ART_VFX "))
            witnesses.append(one_witness(logtext,"LAVA_ART_PHYSICAL "));cosmetics.append(one_witness(logtext,"LAVA_ART_VFX "))
            assert all(v==witnesses[0] for v in witnesses[1:]), "Visual lava modes changed physical/thermal terminal witnesses"
            assert not cosmetics[0]["mode"] and all(c["mode"] for c in cosmetics[1:]), "Lava visual modes were not independently exercised"
            assert cosmetics[0]["ambient_bursts"]>cosmetics[1]["ambient_bursts"] and all(c["ambient_bursts"]==cosmetics[1]["ambient_bursts"] for c in cosmetics[2:]), "Unexpected cosmetic ambient cadence"
            trace.with_suffix(".validation").write_text(f"PASS exact {len(witnesses)}-mode physical and thermal terminal witnesses; only cosmetic ambient cadence reduced\n")
            count+=1
        elif policy=="caldera_expedition":
            run_logged([sys.executable,"tests/validate_caldera_expedition_trace.py",str(trace)],trace.with_suffix(".validation"),60);count+=1
        elif policy=="irish_mapped_terminal":
            run_logged([sys.executable,"tests/validate_irish_mapped_terminal.py",str(trace)],trace.with_suffix(".validation"),60);count+=1
        elif policy=="swiss_optional_routes":
            run_logged([sys.executable,"tests/validate_swiss_optional_routes.py",str(trace)],trace.with_suffix(".validation"),60);count+=1
        elif policy=="swiss_physical_rest":
            run_logged([sys.executable,"tests/validate_swiss_physical_rest.py",str(trace)],trace.with_suffix(".validation"),60);count+=1
        elif policy=="highland_natural":
            run_logged([sys.executable,"tests/validate_highland_natural.py",str(trace),str(log)],trace.with_suffix(".validation"),60);count+=1
        elif policy=="terminal_telemetry":
            run_logged([sys.executable,"tests/validate_terminal_telemetry.py",str(trace),str(log)],trace.with_suffix(".validation"),60);count+=1
        elif policy=="terrain_fx":
            run_logged([sys.executable,"tests/validate_tire_terrain_fx.py",*[str(t) for t in traces]],trace.with_suffix(".validation"),60);count+=len(traces)
        elif name=="everest_launch_ui":
            run_logged([sys.executable,"tests/validate_geographic_rest.py",str(trace)],out/"everest-launch-ui-specific.validation",60)
            count+=1
        elif name=="career_giant_impact":
            geographic=out/f"{name}.session02.jsonl"
            run_logged([sys.executable,"tests/validate_geographic_rest.py",str(geographic),"--require-valley-continuation"],out/"geographic-rest-specific.validation",60)
            count+=1
        elif policy=="career_mastery":
            run_logged([sys.executable,"tests/validate_career_mastery.py",str(trace),"--all-effects"],trace.with_suffix(".validation"),60);count+=1
        elif policy=="persistent_wildlife":
            run_logged([sys.executable,"tests/validate_persistent_wildlife.py",str(trace)],trace.with_suffix(".validation"),60);count+=1
        elif policy=="career_wildlife":
            run_logged([sys.executable,"tests/validate_career_wildlife.py",*[str(t) for t in traces]],trace.with_suffix(".validation"),60);count+=len(traces)
        elif policy=="industrial_art":
            run_logged([sys.executable,"tests/validate_industrial_materials.py"],trace.with_suffix(".validation"),60);count+=1
        elif policy=="industrial_course":
            run_logged([sys.executable,"tests/validate_industrial_course.py",*[str(t) for t in traces]],trace.with_suffix(".validation"),60);count+=len(traces)
        elif policy=="farm":
            for t in traces:
                run_logged([sys.executable,"tests/validate_farm_trace.py",str(t)],t.with_suffix(".validation"),60);count+=1
        elif policy=="avalanche":
            for t in traces:
                run_logged([sys.executable,"tests/validate_avalanche_trace.py",str(t),"--rest-policy","legacy" if "--storm-legacy-rest" in extra else "supported"],t.with_suffix(".validation"),60)
                count+=1
        elif policy=="trials":
            run_logged([sys.executable,"tests/validate_tire_trials_trace.py",*[str(t) for t in traces]],trace.with_suffix(".validation"),60);count+=len(traces)
        elif policy=="advanced_trials":
            run_logged([sys.executable,"tests/validate_advanced_trials.py",*[str(t) for t in traces]],trace.with_suffix(".validation"),60);count+=len(traces)
        elif policy=="creator":
            trace.with_suffix(".validation").write_text(validate_creator(trace));count+=1
        assertions=count_assertions(logtext)
        if name in REVIEW_EXACT_HEADLESS:
            if assertions!=REVIEW_EXACT_HEADLESS[name] or len(re.findall(r"^PASS ",logtext,re.M))!=assertions:
                raise RuntimeError(f"Exact review assertion count changed: {name} {assertions} expected {REVIEW_EXACT_HEADLESS[name]}")
            if re.search(r"^FAIL |SCRIPT ERROR:|Parse Error",logtext,re.M|re.I):
                raise RuntimeError(f"Actual review error marker: {name}")
        if name=="normal_camera_near_collinear":
            validate_normal_camera_warning_gate(logtext,assertions)
            if not traces:
                raise RuntimeError("missing actual normal-camera trace")
        result={"suite":name,"status":"pass","assertions":assertions,"trace_validations":count,"seconds":round(time.monotonic()-start,2)}
    except (RuntimeError,AssertionError,subprocess.TimeoutExpired,ValueError,OSError) as error:
        result={"suite":name,"status":"fail","error":str(error),"seconds":round(time.monotonic()-start,2)}
    print(json.dumps(result),flush=True)
    return result
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot",default=os.environ.get("GODOT","godot"))
    parser.add_argument("--out",type=Path,required=True)
    parser.add_argument("--jobs",type=int,default=1,choices=[1,2,3,4])
    parser.add_argument("--timeout",type=int,default=360)
    selection=parser.add_mutually_exclusive_group()
    selection.add_argument("--only",nargs="+",help="Run just named suites (not full gate coverage)")
    selection.add_argument("--shard",type=parse_shard,help="Complete registry partition, 1-based INDEX/COUNT")
    args=parser.parse_args()
    try:
        chosen=select_suites(args.only,args.shard)
    except ValueError as error:
        parser.error(str(error))
    out=args.out.resolve()
    out.mkdir(parents=True,exist_ok=True)
    if (out/"isolated-saves").exists() or any(out.glob("*.jsonl")):
        raise RuntimeError("Choose a fresh output directory to avoid mixing old saves/traces.")
    for key,subdir in [("XDG_CONFIG_HOME","editor-config"),("XDG_CACHE_HOME","editor-cache"),("XDG_DATA_HOME","editor-data")]:
        folder=out/subdir
        folder.mkdir(exist_ok=True)
        os.environ[key]=str(folder)
    run_logged([args.godot,"--headless","--path",str(ROOT),"--editor","--import","--quit"],out/"import.log",args.timeout)
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.jobs) as pool:
        results=list(pool.map(lambda s:run_suite(s,args,out),chosen))
    summary={"schema":SUMMARY_SCHEMA,"source_commit":source_commit(),"registry_sha256":registry_digest(),
             "selection":"only" if args.only is not None else ("shard" if args.shard else "full"),
             "shard_index":args.shard[0] if args.shard else 1,
             "shard_count":args.shard[1] if args.shard else 1,
             "suites":len(results),"passed":sum(r["status"]=="pass" for r in results),
             "assertions":sum(r.get("assertions",0) for r in results),
             "trace_validations":sum(r.get("trace_validations",0) for r in results),
             "results":results}
    (out/"summary.json").write_text(json.dumps(summary,indent=2)+"\n")
    print(json.dumps(summary,indent=2))
    return int(summary["passed"]!=summary["suites"])
if __name__=="__main__":
    sys.exit(main())
