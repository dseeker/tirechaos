#!/usr/bin/env python3
"""Independent packaged/source startup trace and named-profile parity check."""
import json,sys
from pathlib import Path
out=Path(sys.argv[1])
def read(name):
    rows=[json.loads(line) for line in (out/(name+".jsonl")).read_text().splitlines() if line.strip()]
    assert rows and rows[0]["event"]=="session_start" and rows[-1]["event"]=="session_end",name
    assert all(r["seq"]==i for i,r in enumerate(rows,1)),name
    assert not any(r["event"] in ("launch","career_attempt_result","run_complete") for r in rows),name
    return rows
def event(rows,name):
    found=[r["data"] for r in rows if r["event"]==name]
    assert len(found)==1,(name,len(found))
    return found[0]
def has(rows,name):return any(r["event"]==name for r in rows)
clean=read("clean")
assert event(clean,"stage_loaded")["biome"]==0 and not has(clean,"dolomite_profile_selected")
default,named,explicit,negative,fallback=[read(n) for n in ("default","named","explicit","negative","fallback")]
for rows in (default,named,explicit,negative,fallback):assert event(rows,"stage_loaded")["biome"]==2
ev=[event(rows,"dolomite_profile_selected") for rows in (default,named,explicit,negative,fallback)]
old,a,b,no,fail=ev
assert old["actual_profile"]==no["actual_profile"]==fail["actual_profile"]=="authored_strata"
assert not old["named_opt_in"] and no["named_opt_in"] and fail["named_opt_in"]
assert not old["requested_flags"] and not no["requested_flags"] and fail["fallback_reason"]=="survey asset unavailable"
assert old["actual_material"]==no["actual_material"]==fail["actual_material"]
assert old["material_flags"]==no["material_flags"]==fail["material_flags"] and old["material_flags"]["strata_art"] and old["material_flags"]["alpine_art"]
assert not old["material_flags"]["survey_terrain"] and not old["material_flags"]["survey_art"]
for rows in (default,negative,fallback):
    assert has(rows,"dolomite_alpine_layout") and not has(rows,"dolomite_survey_source") and not has(rows,"dolomite_survey_habitat")
assert a["named_opt_in"] and not b["named_opt_in"] and a["actual_profile"]==b["actual_profile"]=="surveyed"
assert a["requested_flags"]==b["requested_flags"] and len(a["requested_flags"])==11 and not a["fallback_reason"] and not b["fallback_reason"]
assert a["actual_material"]==b["actual_material"] and a["actual_material"].endswith("dolomite_survey_directional_wall.gdshader")
assert a["material_flags"]==b["material_flags"]
for flag in ("survey_terrain","survey_art","survey_cliffs","survey_fractures","survey_native_ortho","survey_whole_ortho","survey_directional_strata","survey_mapped_plateau_turf"):
    assert a["material_flags"][flag] is True,flag
for x in (a,b):
    assert x["terrain_stream"]["survey_adaptive_tiles"]==1024 and x["terrain_stream"]["fine_spacing_m"]==1 and x["camera_far_m"]==65000
    # Native package startup is headless; scenic meshes are intentionally not emitted.
    assert not x["terrain_stream"]["geographic_horizon"]
sa,sb=[event(rows,"dolomite_survey_source") for rows in (named,explicit)]
for key in ("posts","source_spacing_m","original_float32_hash","full_source_hash","absolute_launch_elevation_m","physical_grid_m","world_map_m"):
    assert sa[key]==sb[key],key
assert sa["posts"]==11296321 and sa["source_spacing_m"]==2.5
assert sa["original_float32_hash"]=="f0e04ccfe62e95906a0f6c972e046a04a8847c435a381589518ffc2b25988b28"
ha,hb=[event(rows,"dolomite_survey_habitat") for rows in (named,explicit)]
for key in ("macro","surveyed_game_sites","survey_canopy_plans","survey_talus_plans","cosmetic_gravel","forest_islands"):
    assert ha[key]==hb[key],key
assert ha["dense_forest"]["field_digest"]==hb["dense_forest"]["field_digest"]
assert ha["dense_forest"]["physical_sites"]==hb["dense_forest"]["physical_sites"]==53805
assert ha["mapped_plateau"]["built"]==hb["mapped_plateau"]["built"]==55
assert ha["mapped_plateau"]["physical_collider_triangles"]==hb["mapped_plateau"]["physical_collider_triangles"]
assert event(named,"stage_loaded")==event(explicit,"stage_loaded")
assert event(default,"stage_loaded")==event(negative,"stage_loaded")==event(fallback,"stage_loaded")
summary={"clean_start_stage":0,"default":"authored_strata","negative":"authored_strata","missing_source":"authored_strata","named":"surveyed","explicit":"surveyed","named_explicit_same_requested_flags":a["requested_flags"],"actual_shader_flags":a["material_flags"],"original_source_hash":sa["original_float32_hash"],"source_posts":sa["posts"],"physical_stream_grid_m":a["terrain_stream"]["fine_spacing_m"],"adaptive_tiles":a["terrain_stream"]["survey_adaptive_tiles"],"actual_mapped_buildings":ha["mapped_plateau"]["built"],"actual_dense_physical_sites":ha["dense_forest"]["physical_sites"],"same_forest_digest":ha["dense_forest"]["field_digest"],"same_actual_target_count":event(named,"stage_loaded")["targets"],"headless_startup_only":True,"visual_hardware_gpu_proof":False,"no_launch_or_award":True}
(out/"package-profile-summary.json").write_text(json.dumps(summary,indent=2)+"\n")
print("PACKAGE GEOGRAPHIC PROFILE ACTUAL PASS",json.dumps(summary))
