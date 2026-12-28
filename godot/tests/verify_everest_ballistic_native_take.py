#!/usr/bin/env python3
"""Independent raw actual Everest capture, time, solver and camera gate.
A pass is an actual technical take pending full human frame/clip review.
It is not a GPU performance, native DOF/bokeh, or marketing quality claim.
"""
import argparse
import collections
import hashlib
import json
import math
from pathlib import Path
import sys

import numpy as np
from PIL import Image
from verify_capture_clock import read_manifest, validate_manifest

TARGET = "EVEREST-TARGET-1474"
N = 150
SIZE = (1280, 720)

def need(ok, msg):
    if not ok:
        raise ValueError(msg)

def norm(v):
    need(isinstance(v, list) and len(v) == 3 and all(isinstance(x,(int,float)) and math.isfinite(x) for x in v), "nonfinite or missing actual 3D vector")
    return math.sqrt(sum(x*x for x in v))

def delta(a,b):
    return norm([x-y for x,y in zip(a,b)])

def sha(path):
    need(path.is_file() and not path.is_symlink(), f"missing actual regular file: {path.name}")
    return hashlib.sha256(path.read_bytes()).hexdigest()

def close(a,b,tol=1e-4):
    return abs(a-b) <= tol

def angle_between(a,b):
    na,nb=norm(a),norm(b)
    need(na>0 and nb>0,"invalid zero physical angle vector")
    return math.acos(max(-1,min(1,sum(x*y for x,y in zip(a,b))/(na*nb))))

def verify(folder, source):
    d = read_manifest(folder/"take.json")
    clock = validate_manifest(d,source) # exact accepted independent scheduler witness
    need(d.get("true_scale_regional_dem") is True and d.get("survey_relief_visual") is True and d.get("source_current_survey_texture") is True and d.get("actual_dem_dimensions")==[257,257] and d.get("terrain_spacing_m")==30, "wrong scene or missing actual current surveyed geographic source and visual material")
    need(d["renderer"]=="forward_plus" and d["driver"]=="vulkan" and d["display"] not in ("headless","") and bool(d["device"]), "actual native displayed renderer")
    need(d["staged_not_natural"] is True and d["runtime_game_director_after_release"] is True, "actual declared staging and real runtime camera")
    need(d["actual_target_id"]==TARGET and d["tire_id"]=="monster_truck" and d["tire_mass_kg"]==205, "exact qualified named dynamic target/tire")
    route=d["actual_swept_route"]
    need(route["id"]==TARGET and route["target_mass_kg"]==480 and route["actual_named_swept_contact"] is True and route["dem_ray_start"] is True and route["dem_ray_target"] is True, "actual measured Jolt ray and named shape sweep")
    need(route["sphere"]["ok"] is True and route["cylinder"]["ok"] is True and route["cylinder"]["time"]>=.38 and route["initial_clearance_m"]>=4 and route["source_relief"]["relief_60m"]>=20, "actual measured clear ballistic source region")
    need(delta(route["start"],[-48.2651634,3663.8796387,-192.8679199])<.25 and delta(route["velocity"],[-5.9746604,-22,-21.1731777])<.1 and delta(route["spin"],[-25.4334736,7.1056366,4.0596828])<.15, "native actual qualified initial release tolerance")
    need(tuple(d["frame_size"])==SIZE and len(d["rows"])==N, "actual native720p150")
    raw=[json.loads(line) for line in (folder/"runtime.jsonl").read_text().splitlines() if line.strip()]
    need(raw and raw[0]["event"]=="session_start" and raw[-1]["event"]=="session_end" and raw==d["actual_runtime_events"], "complete exact original runtime trace")
    start=raw[0]["data"]
    need(start["renderer"]=="forward_plus" and start["display_driver"]==d["display"] and start["physics_hz"]==120 and start["sample_stride"]==1, "actual trace renderer/clock source")
    need(all(r["seq"]==i+1 for i,r in enumerate(raw)) and all(a["physics_tick"]<=b["physics_tick"] for a,b in zip(raw,raw[1:])), "actual ordered full trace")
    hits=[r for r in raw if r["event"]=="physical_target_hit" and r["data"].get("id")==TARGET and r["data"].get("source")=="tire"]
    need(len(hits)==1 and hits[0]["data"]["speed_mps"]>=25 and hits[0]["data"]["normal_impulse_ns"]>0,"real unique high-speed target solver hit")
    enter=[r for r in raw if r["event"]=="impact_cinematic_enter" and r["data"].get("id")==TARGET and r["data"].get("duration_real_s")==4]
    exits=[r for r in raw if r["event"]=="impact_cinematic_exit" and close(r["data"].get("elapsed_real_s",0),4)]
    need(enter and exits and hits[0]["physics_tick"]<=enter[0]["physics_tick"]<exits[0]["physics_tick"], "real named four-second geographic impact orbit")
    contacts=[r for r in raw if r["event"]=="snow_contact" and r["data"].get("impulse_ns",0)>0]
    releases=[r for r in raw if r["event"]=="snow_avalanche_release" and r["data"].get("impulse_ns",0)>0]
    need(contacts and releases and contacts[0]["physics_tick"]>=hits[0]["physics_tick"] and releases[0]["physics_tick"]>=contacts[0]["physics_tick"],"genuine post-hit ground contact and subsequently physically released snow")
    release=releases[0]["data"]
    need(release["tire_mass_kg"]==205 and release["chunks"]>=3 and release["mass_kg"]>0 and release["initial_momentum_ns"]<=release["impulse_ns"]*.2+1e-3 and release["initial_energy_j"]<=release["normal_energy_j"]*.1+1e-3, "actual finite physical snow release impulse/energy")
    phys=d["physical_witness"]
    need(phys["pre_clear_rows"]>=3 and phys["pre_drop_m"]>=8 and phys["pre_horizontal_m"]>=6 and phys["pre_axis_rad"]>.25 and phys["post_velocity_angle_rad"]>.15 and phys["actual_orbit_done"] is True and phys["post_orbit_move_m"]>=1, "actual airborne drop, rotating tire, post-impact physical deflection and continued descent")
    rows=d["rows"];active=[r for r in rows if r["impact_active"]]
    first_hit=next((i for i,r in enumerate(rows) if r["actual_target_hit"]),-1)
    need(first_hit>0 and all(r["actual_target_hit"] for r in rows[first_hit:]),"actual named hit camera frame order")
    before=rows[:first_hit+1]
    launch=route["start"]
    need(sum(r["clearance_m"]>1 for r in before)==phys["pre_clear_rows"] and close(max(launch[1]-r["tire"][1] for r in before),phys["pre_drop_m"],.002) and close(max(math.hypot(launch[0]-r["tire"][0],launch[2]-r["tire"][2]) for r in before),phys["pre_horizontal_m"],.002),"actual measured pre-hit position/clearance recomputation")
    need(close(max(angle_between(route["initial_axis"],r["axis"]) for r in before),phys["pre_axis_rad"],.002),"actual measured tire axle rotation recomputation")
    incoming=rows[first_hit-1]["velocity"]
    need(close(max(angle_between(incoming,r["velocity"]) for r in rows[first_hit:] if norm(r["velocity"])>1),phys["post_velocity_angle_rad"],.002),"actual post-shock physical direction recomputation")
    first_restore=next((i for i,r in enumerate(rows) if i>first_hit and not r["impact_active"] and r["impact_elapsed"]>=4),-1)
    need(first_restore>first_hit and close(max(delta(r["tire"],rows[first_restore]["tire"]) for r in rows[first_restore:]),phys["post_orbit_move_m"],.002),"actual continuous post-orbit motion recomputation")
    need(112<=len(active)<=122 and min(r["time_factor"] for r in active)<=.35 and rows[-1]["time_factor"]==1 and not rows[-1]["impact_active"] and rows[-1]["state"]=="RUNNING","actual slow and resumed gameplay")
    need(all(r["impact_id"]==TARGET for r in active), "actual named impact camera")
    full=sum(r["actual_tire_full"] for r in active)
    near=sum(r["camera_distance_m"]<=12 and .18<=r["tire_height_ratio"]<=.9 for r in active)
    safe=sum(r["camera_sphere_clear_all_bodies"] and r["actual_subject_los"] for r in active)
    pairs=[r for r in active if r["impact_paired"]]
    visible_pairs=sum(r["target_visible"] and r["target_los"] for r in pairs)
    need(full>=.85*len(active) and near>=.7*len(active) and safe>=.95*len(active) and pairs and visible_pairs>=.8*len(pairs) and min(r["camera_ground_clearance_m"] for r in active)>.3,"actual 85% full /70% close /95% camera safety /80% paired target")
    a=active[0]["relative_camera"]
    def bearing(v):return math.atan2(v[2],v[0])
    angle=max(abs(math.atan2(math.sin(bearing(r["relative_camera"])-bearing(a)),math.cos(bearing(r["relative_camera"])-bearing(a)))) for r in active)
    need(angle>=1,"actual moving orbit angular coverage")
    corrected=[r for r in active if r["camera_review"].get("range_corrected")]
    need(corrected and all(r["camera_review"]["range_clear"] and r["camera_review"]["actual_eye_matches"] and r["camera_review"]["actual_final_sphere_clear"] and r["camera_review"]["actual_subject_los"] for r in corrected),"actual accepted correction and final eye proof")
    after=[r for r in rows if r["actual_target_hit"]]
    target=d["target_witness"]
    need(after and len([r for r in after if r["target_visible"]])>=3 and target["max_delta_v_mps"]>=2 and target["max_displacement_m"]>=2, "visible real moved named rock")
    need(delta(after[0]["target_pos"],target["hit_pos"])<1e-4 and close(max(delta(r["target_pos"],target["hit_pos"]) for r in after),target["max_displacement_m"],.002) and close(max(delta(r["target_velocity"],target["before_velocity"]) for r in after),target["max_delta_v_mps"],.002), "actual observed target displacement/velocity recomputation")
    chunks=collections.defaultdict(list)
    for r in rows:
        for c in r["snow_chunks"]:chunks[c["id"]].append(c)
    snow=d["snow_witness"];visible_snow=0
    for id,w in snow.items():
        obs=chunks[id]
        need(obs and w["mass_kg"]>0 and all(close(delta(c["position"],w["origin"]),c["distance_m"],.002) for c in obs),"actual snow origin/movement consistency")
        need(close(max(c["distance_m"] for c in obs),w["max_distance_m"],.002) and close(max(norm(c["velocity"]) for c in obs),w["max_speed_mps"],.002) and sum(c["mesh_visible"] for c in obs)==w["visible_frames"],"actual snow witness recomputation")
        if w["max_distance_m"]>=.1 and w["max_speed_mps"]>=.3 and w["visible_frames"]>=2:visible_snow+=1
    need(visible_snow>=3,"three actually displaced and visible snow chunks")
    plume=sum(any(f["emitting"] and f["framed"] and f["mesh_visible"] and f["amount"]>0 for f in r["snow_plumes"]) for r in rows)
    need(plume>=2 and rows[-1]["snow_contact_fx"]["rendered"] is True and rows[-1]["snow_contact_fx"]["landing_bursts"]>0 and rows[-1]["snow_contact_fx"]["powder_emitted"]>0 and rows[-1]["snow_contact_fx"]["rut_count"]>0,"actual native framed plume and real snow contact effects")
    files=sorted(folder.glob("frame_*.png"))
    need(len(files)==N,"all 150 actual raw PNG files")
    hashes=set()
    for i,(p,r) in enumerate(zip(files,rows)):
        need(p.name==f"frame_{i:04d}.png" and r["frame"]==i and r["draw_calls"]>0 and r["primitives"]>0,"actual frame identity and render counters")
        digest=sha(p);need(digest==r["sha256"],"actual raw image SHA256")
        hashes.add(digest)
        with Image.open(p) as im:
            need(im.format=="PNG" and im.size==SIZE and im.mode in ("RGB","RGBA"),"actual raw PNG type/size")
            im.verify()
        with Image.open(p) as im:
            im.load()
            rgb=np.asarray(im.convert("RGB"))
        scene=rgb[180:600,320:960]
        need(float(np.std(scene))>5 and len(np.unique(scene[::8,::8].reshape(-1,3),axis=0))>30,"nonflat actual native frame (not subjective acceptance)")
    need(len(hashes)>=N*.97,"distinct actual source frame bytes")
    return {"verdict":"ACTUAL_NATIVE_TECHNICAL_GATE_PASS_PENDING_FULL_VISUAL_REVIEW","source_sha":source,"clock":clock,"actual_unique_pngs":len(hashes),"runtime_sha256":sha(folder/"runtime.jsonl"),"hit_speed_mps":hits[0]["data"]["speed_mps"],"impulse_ns":hits[0]["data"]["normal_impulse_ns"],"target_displacement_m":target["max_displacement_m"],"actual_visible_snow_chunks":visible_snow,"actual_visible_plume_frames":plume,"active_frames":len(active),"full_frames":full,"close_frames":near,"safe_frames":safe,"pair_visible_frames":visible_pairs,"paired_frames":len(pairs),"actual_orbit_angle":angle,"device":d["device"],"native_portrait_bokeh_measured":False,"independent_visual_review_required":True}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--take-dir",type=Path,required=True)
    p.add_argument("--expect-source-sha",required=True)
    a=p.parse_args()
    try:
        print(json.dumps(verify(a.take_dir,a.expect_source_sha),indent=2))
    except (ValueError,TypeError,KeyError,OSError,IndexError,AttributeError) as e:
        print("REJECT actual Everest take:",e,file=sys.stderr);return 1
    return 0
if __name__=="__main__":raise SystemExit(main())
