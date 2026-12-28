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
from verify_snow_plume_witness import moving as plume_moving, frozen as plume_frozen

COMPOSITION = "a94711f49319aff66147b4a3947428ad63912934"
MASK = "8a3df0453da3e1558938ea280d5874299943f694208ed0b3c3bde4343308fc95"
SHADER = "res://shaders/everest_geospatial_dated_snow.gdshader"
BASE_SHADER = "res://shaders/everest_geospatial.gdshader"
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

def swept_route(route):
    need(route["id"]==TARGET and route["actual_named_swept_contact"] and route["dem_ray_start"] and route["dem_ray_target"],"actual measured named swept route")
    for name in ("sphere","cylinder"):
        sweep=route[name]
        need(sweep["ok"] and sweep["mode"]=="swept" and 0<=sweep["safe"]<sweep["unsafe"]<1.0,"actual swept contact mode and strict safe/unsafe fractions")
def binding(b):
    need(b["active"] is True and b["active_mask_meta"] is True and b["material_shader"]==SHADER and b["mask_file_sha256"]==MASK and b["mask_size"]==[769,769],"actual native dated snow source binding")
    need(b["target_id"]==TARGET and b["target_live_visible_child"] is True and b["target_radial_source"]=="rock_09" and b["target_index_count"]==3840 and b["target_maps"]==[f"res://assets/terrain/marble_cliff_03_{r}.jpg" for r in ("albedo","normal","roughness")],"actual target live visual child and actual radial PBR binding")
def verify(folder, source):
    d = read_manifest(folder/"take.json")
    clock = validate_manifest(d,source) # exact accepted independent scheduler witness
    need(d["composition_source_sha"]==COMPOSITION,"wrong exact source composition")
    binding(d["actual_art_binding"])
    need(d.get("true_scale_regional_dem") is True and d.get("survey_relief_visual") is True and d.get("source_current_survey_texture") is True and d.get("actual_dem_dimensions")==[257,257] and d.get("terrain_spacing_m")==30, "wrong scene or missing actual current surveyed geographic source and visual material")
    need(d["renderer"]=="forward_plus" and d["driver"]=="vulkan" and d["display"] not in ("headless","") and bool(d["device"]), "actual native displayed renderer")
    need(d["staged_not_natural"] is True and d["runtime_game_director_after_release"] is True, "actual declared staging and real runtime camera")
    need(d["actual_target_id"]==TARGET and d["tire_id"]=="monster_truck" and d["tire_mass_kg"]==205, "exact qualified named dynamic target/tire")
    route=d["actual_swept_route"]
    swept_route(route)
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
    for r in rows: binding(r["actual_art_binding"])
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
    complete_pairs=sum(r["actual_pair_envelope"].get("full",False) and r["actual_pair_envelope"].get("target_height",1) <= .90 for r in pairs)
    need(complete_pairs>=.8*len(pairs),"actual full moving target+tire conservative envelope remains >=80%")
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
    old_birth_flag_frames=sum(any(f["emitting"] and f["framed"] and f["mesh_visible"] and f["amount"]>0 for f in r["snow_plumes"]) for r in rows)
    live_plume=plume_moving(folder/"take.json")
    plume=len(live_plume["native_frames_for_human_review"])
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
    return {"verdict":"ACTUAL_NATIVE_TECHNICAL_GATE_PASS_PENDING_FULL_VISUAL_REVIEW","source_sha":source,"clock":clock,"actual_unique_pngs":len(hashes),"runtime_sha256":sha(folder/"runtime.jsonl"),"hit_speed_mps":hits[0]["data"]["speed_mps"],"impulse_ns":hits[0]["data"]["normal_impulse_ns"],"target_displacement_m":target["max_displacement_m"],"actual_visible_snow_chunks":visible_snow,"actual_live_plume_bound_frames":plume,"legacy_birth_flag_frames":old_birth_flag_frames,"full_pair_envelope_frames":complete_pairs,"active_frames":len(active),"full_frames":full,"close_frames":near,"safe_frames":safe,"pair_visible_frames":visible_pairs,"paired_frames":len(pairs),"actual_orbit_angle":angle,"device":d["device"],"native_portrait_bokeh_measured":False,"independent_visual_review_required":True}

def replay_source(folder,source):
    d=json.loads((folder/"source.json").read_text())
    need(d["source_sha"]==source and d["composition_source_sha"]==COMPOSITION and d["separate_replay"] is True and d["renderer"]=="forward_plus" and d["driver"]=="vulkan" and d["display"] not in ("headless",""),"wrong separate actual native replay source")
    binding(d["actual_art_binding"])
    p=folder.parent/"runtime.jsonl"
    need(sha(p)==d["runtime_sha256"],"actual complete separate replay trace hash")
    raw=[json.loads(line) for line in p.read_text().splitlines() if line]
    need(raw[0]["event"]=="session_start" and raw[-1]["event"]=="session_end","complete separate replay actual runtime trace")
    hits=[r for r in raw if r["event"]=="physical_target_hit" and r["data"].get("id")==TARGET and r["data"].get("source")=="tire"]
    need(len(hits)==1 and hits[0]["data"]["speed_mps"]>=25 and hits[0]["data"]["normal_impulse_ns"]>0,"real separate named target contact")
    swept_route(d["route"])
    return d

def verify_frozen_plume(folder,source):
    replay_source(folder,source)
    return plume_frozen(folder/"frozen-ab.json")

def native_image(path,digest):
    need(sha(path)==digest,"matched raw image hash")
    with Image.open(path) as im:
        need(im.format=="PNG" and im.size==SIZE,"matched native 720p raw image")
        return np.asarray(im.convert("RGB"),dtype=np.int16)

def verified_source_roi(doc,mask_file,require_negative=True):
    need(sha(mask_file)==MASK and doc["mask_sha256"]==MASK,"exact independent actual hard source mask")
    with Image.open(mask_file) as image:
        need(image.format=="PNG" and image.size==(769,769) and image.mode=="RGBA","exact source mask type")
        source=np.asarray(image)
    outputs={}
    for name in ("positive","negative"):
        roi=np.zeros((720,1280),dtype=bool)
        tiles=doc["hard_source_roi"][name]
        need(len(tiles)>=4 if name=="positive" or require_negative else True,"missing visible hard source or zero-source control samples")
        for tile in tiles:
            x,y,w,h=tile["rect"]
            need(w==h==25 and 0<=x<x+w<=1280 and 0<=y<y+h<=720 and len(tile["samples"])==5,"actual sampled tile dimensions")
            expected=[[x,y],[x+w,y],[x,y+h],[x+w,y+h],[x+13,y+13]]
            for sample,pixel in zip(tile["samples"],expected):
                need(sample["pixel"]==pixel and sample["group"]=="everest_snow_surface","actual first-hit terrain sample identity")
                wx,wy,wz=sample["world"]
                need(all(math.isfinite(v) for v in sample["world"]+sample["normal"]) and sample["normal"][1]>=.50,"actual qualified terrain sample")
                i,j=sample["mask_post"]
                need(i==math.floor((wx+3840)/10+.5) and j==math.floor((wz+1920)/10+.5) and 1<=i<768 and 1<=j<768,"source coordinate registration mismatch")
                local=source[j-1:j+2,i-1:i+2]
                if name=="positive":
                    need(sample["class"]=="hard_both_date" and np.all(local==[255,255,0,255]),"not actual hard-qualified both-date source")
                else:
                    need(sample["class"]=="hard_zero" and np.all(local==0),"not actual hard-zero control")
            need(not roi[y:y+h,x:x+w].any(),"duplicate source tile")
            roi[y:y+h,x:x+w]=True
        outputs[name]=roi
    need(not (outputs["positive"] & outputs["negative"]).any(),"overlapping source controls")
    return outputs

def verify_matched_art(folder,source,mask_file):
    replay_source(folder,source)
    d=json.loads((folder/"matched-art.json").read_text())
    need(d["accepted_source"] and d["restored"] and d["terrain_nodes"]>0 and TARGET in d["target_ids"],"matched actual target and terrain source witness")
    arms=d["arms"]
    expected=[("base_a",False,False),("snow_a",True,False),("target_a",False,True),("base_repeat",False,False),("combined_a",True,True),("snow_repeat",True,False),("target_repeat",False,True)]
    need([(r["name"],r["snow"],r["target_art"]) for r in arms]==expected,"actual independent source art arms")
    need(all(r["state"]==d["before"] and r["draw_calls"]>0 and r["target_arm_bound"] is True and r["terrain_arm_bound"] is True and r["actual_shader"]==(SHADER if r["snow"] else BASE_SHADER) for r in arms) and all(a["engine_process_frame"]<b["engine_process_frame"] for a,b in zip(arms,arms[1:])),"exact same physical camera state and active material in actual distinct draws")
    images={r["name"]:native_image(folder/(r["name"]+".png"),r["sha256"]) for r in arms}
    mask=np.zeros((720,1280),dtype=bool)
    x,y,w,h=d["target_roi"]
    need(x>=0 and y>=0 and x+w<=1280.001 and y+h<=720.001 and w*h>=1024,"actual projected named target ROI")
    mask[math.floor(y):math.ceil(y+h),math.floor(x):math.ceil(x+w)]=True
    def diff(a,b):
        return np.max(np.abs(images[a]-images[b]),axis=2)
    base_noise=diff("base_a","base_repeat")
    rois=verified_source_roi(d,mask_file,require_negative=False)
    report={"scope":"actual close positive + named target; separate wide zero-source control mandatory","close_hard_zero_tiles":len(d["hard_source_roi"]["negative"])}
    for name in ("snow","target"):
        roi=mask if name=="target" else rois["positive"]
        repeat=diff(name+"_a",name+"_repeat")
        ab=diff(name+"_a","base_a");ab2=diff(name+"_repeat","base_repeat")
        noise=max(float(repeat[roi].mean()),float(base_noise[roi].mean()))
        delta=min(float(ab[roi].mean()),float(ab2[roi].mean()))
        confirmed=int(((ab>=8)&(ab2>=8)&(repeat<=4)&(base_noise<=4)&roi).sum())
        need(delta>=max(.5,noise*3) and confirmed>=max(16,int(roi.sum()*.001)),f"actual {name} visible source delta does not exceed repeat noise")
        report[name]={"mean_delta":delta,"mean_repeat_noise":noise,"confirmed_pixels":confirmed}
    report["human_review"]="required on original, independent arms and combined actual raw images"
    return report

def verify_wide_control(folder,source,mask_file):
    proof=json.loads((folder/"source.json").read_text())
    need(proof["source_sha"]==source and proof["composition_source_sha"]==COMPOSITION and proof["separate_replay"] is True and proof["staged_control"] is True and proof["not_named_target_shot"] is True and proof["renderer"]=="forward_plus" and proof["driver"]=="vulkan" and proof["display"] not in ("headless","") and bool(proof["device"]),"wrong actual separate VISTA control source")
    need(proof["source_tick"]==168 and proof["actual_dem_ray"] and proof["actual_matching_pose"] and proof["actual_view"]==3 and proof["manual"]==0 and proof["score"]==250 and proof["mask_sha256"]==MASK and proof["material_shader"]==SHADER,"actual legal source control pose and binding")
    need(delta(proof["start"],[-500,3348.05297851562,-300])<.05 and delta(proof["velocity"],[0,-18,18])<.01 and delta(proof["tire"],[-506.338470458984,3326.39282226562,-284.756103515625])<.25 and delta(proof["tire_velocity"],[-12.9262409210205,-5.82473564147949,-1.08164656162262])<.25 and delta(proof["camera"],[-500.821472167969,3358.24462890625,-329.835144042969])<3 and abs(proof["fov"]-53.1301002502441)<1,"actual exact source pose tolerances")
    runtime=folder.parent/"runtime.jsonl"
    need(sha(runtime)==proof["runtime_sha256"],"actual wide separate runtime hash")
    raw=[json.loads(line) for line in runtime.read_text().splitlines() if line]
    need(raw and raw[0]["event"]=="session_start" and raw[-1]["event"]=="session_end","actual complete source control trace")
    need(any(r["event"]=="launch" and r["data"].get("mass_kg")==205 for r in raw) and any(r["event"]=="snow_contact" and r["data"].get("impulse_ns",0)>0 for r in raw),"actual real launch and measured terrain contact")
    d=json.loads((folder/"wide-terrain-control.json").read_text())
    need(d["accepted_source"] and d["restored"] and d["source_tick"]==168 and d["terrain_nodes"]>0,"actual separate wide freeze/restore")
    arms=d["arms"]
    expected=[("base_a",False),("snow_a",True),("base_repeat",False),("snow_repeat",True)]
    need([(r["name"],r["snow"]) for r in arms]==expected and all(r["state"]==d["before"] and r["terrain_arm_bound"] is True and r["draw_calls"]>0 and r["actual_shader"]==(SHADER if r["snow"] else BASE_SHADER) for r in arms) and all(a["engine_process_frame"]<b["engine_process_frame"] for a,b in zip(arms,arms[1:])),"actual same wide solver/camera state and active material in distinct draws")
    images={r["name"]:native_image(folder/(r["name"]+".png"),r["sha256"]) for r in arms}
    rois=verified_source_roi(d,mask_file,require_negative=True)
    def diff(a,b):
        return np.max(np.abs(images[a]-images[b]),axis=2)
    base_noise=diff("base_a","base_repeat")
    repeat=diff("snow_a","snow_repeat")
    ab=diff("snow_a","base_a");ab2=diff("snow_repeat","base_repeat")
    pos=rois["positive"];neg=rois["negative"]
    noise=max(float(repeat[pos].mean()),float(base_noise[pos].mean()))
    changed=min(float(ab[pos].mean()),float(ab2[pos].mean()))
    confirmed=int(((ab>=8)&(ab2>=8)&(repeat<=4)&(base_noise<=4)&pos).sum())
    need(changed>=max(.5,noise*3) and confirmed>=max(16,int(pos.sum()*.001)),"actual wide hard-positive source delta does not exceed repeat noise")
    negative_noise=max(float(base_noise[neg].mean()),float(repeat[neg].mean()))
    negative_delta=max(float(ab[neg].mean()),float(ab2[neg].mean()))
    need(negative_delta<=max(.5,negative_noise*2.5),"actual wide hard-zero source control changed beyond repeat noise")
    return {"actual_hard_positive_pixels":int(pos.sum()),"actual_hard_zero_pixels":int(neg.sum()),"positive_mean_delta":changed,"positive_repeat_noise":noise,"positive_confirmed_pixels":confirmed,"negative_mean_delta":negative_delta,"negative_repeat_noise":negative_noise,"human_review":"required"}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--take-dir",type=Path,required=True)
    p.add_argument("--matched-art-dir",type=Path,required=True)
    p.add_argument("--mask-file",type=Path,required=True)
    p.add_argument("--frozen-plume-dir",type=Path,required=True)
    p.add_argument("--wide-terrain-dir",type=Path,required=True)
    p.add_argument("--expect-source-sha",required=True)
    a=p.parse_args()
    try:
        result=verify(a.take_dir,a.expect_source_sha)
        result["separate_matched_art"]=verify_matched_art(a.matched_art_dir,a.expect_source_sha,a.mask_file)
        result["separate_wide_control"]=verify_wide_control(a.wide_terrain_dir,a.expect_source_sha,a.mask_file)
        result["separate_frozen_plume"]=verify_frozen_plume(a.frozen_plume_dir,a.expect_source_sha)
        print(json.dumps(result,indent=2))
    except (ValueError,TypeError,KeyError,OSError,IndexError,AttributeError) as e:
        print("REJECT actual Everest take:",e,file=sys.stderr);return 1
    return 0
if __name__=="__main__":raise SystemExit(main())
