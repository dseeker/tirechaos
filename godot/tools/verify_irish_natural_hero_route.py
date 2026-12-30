#!/usr/bin/env python3
"""Independent real current-source natural hero scout; no raster or media claim."""
import argparse,json,math,pathlib,sys
p=argparse.ArgumentParser();p.add_argument("raw",type=pathlib.Path);a=p.parse_args()
COLLAR={"B0-SITE-52":"pitchfork_rack","B0-SITE-53":"","B0-SITE-54":"apple_press","B0-SITE-55":""}
def unique(rows):
    out={}
    for k,v in rows:
        if k in out:raise ValueError("duplicate key "+k)
        out[k]=v
    return out
def dec(s):return json.loads(s,object_pairs_hook=unique,parse_constant=lambda k:(_ for _ in ()).throw(ValueError(k)))
def load(p):return dec(p.read_text())
def rows(p):return [dec(x) for x in p.read_text().splitlines() if x.strip()]
def need(v,n):
    if not v:raise ValueError(n)
def equal(a,b):
    if isinstance(a,(int,float)) and not isinstance(a,bool) and isinstance(b,(int,float)) and not isinstance(b,bool):
        return math.isfinite(a) and math.isfinite(b) and abs(a-b)<=1e-4
    if type(a)!=type(b):return False
    if isinstance(a,list):return len(a)==len(b) and all(equal(x,y) for x,y in zip(a,b))
    if isinstance(a,dict):return a.keys()==b.keys() and all(equal(a[k],b[k]) for k in a)
    return a==b
def longest(fs):
    count=peak=0
    for f in fs:
        count=count+1 if f["speed_mps"]>=15. else 0
        peak=max(peak,count)
    return peak
def clean_physical(fs):
    first=fs[0]["actual_physics_frame"]
    return [{**{k:v for k,v in r.items() if k not in ("actual_physics_frame","actual_process_frame","camera")},"relative_engine_physics":r["actual_physics_frame"]-first} for r in fs]
def arm(root,tire,cam):
    d=load(root/"actual-hero-summary.json")
    need(d["exact_formal_base"]=="288ddc91b0488c4c94ec1976d49e5660bc032036" and d["tire"]==tire and d["camera_mode"]==cam and d["headless_source_only"] and not d["native_raster_proven"] and not d["public_media_eligible"] and not d["errors"] and d["recordless_save_before"]==d["recordless_save_after"],"actual exact held source and recordless save")
    setup=d["setup"];allobs=rows(root/"hero-observations.jsonl")
    fs=[x["data"] for x in allobs if x["kind"]=="tick"];contacts=[x["data"] for x in allobs if x["kind"]=="accepted_contact"]
    need([x["data"] for x in allobs if x["kind"]=="setup"]==[setup] and contacts==d["actual_contacts"] and len(fs)==d["actual_rows"] and d["actual_last"]==fs[-1],"actual original source complete observation records")
    atlas=d["actual_atlas_selection"]
    need(atlas["requested"]==atlas["actual_spin"]==atlas["actual_map"]==[220.,-27.] and atlas["actual_step"]==[1.,1.] and atlas["actual_confirm_visible"] and not atlas["actual_confirm_disabled"] and atlas["actual_root_contains_center"],"actual original reachable Atlas integer coordinates and visible confirm")
    need(setup["start_xz"]==[220.,-27.] and setup["actual_ahead_elevation_drop_m"]>35 and setup["actual_tire"]==tire and setup["actual_camera_manual"]==(8 if cam=="skate" else 7) and setup["actual_confirm_presses"]==1 and setup["actual_recordless"],"actual predeclared Atlas, source terrain and manual camera")
    launch=setup["actual_launch_body"];speed=setup["actual_launch_speed"]
    need(abs(math.sqrt(sum(x*x for x in launch["velocity"]))-speed)<1e-4 and not launch["frozen"] and (abs(speed-4)<1e-5 if tire=="ultra_mining_truck" else 0<speed<=13.5),"actual original maximum playable launch, not injected")
    need({x["id"]:x["catalog"] for x in setup["actual_catalog"]}==COLLAR and all(not x["broken"] for x in setup["actual_catalog"]),"actual source authored physical target catalog")
    need(len(fs)>=120 and [f["tick"] for f in fs]==list(range(1,len(fs)+1)) and all(fs[i]["actual_physics_frame"]-fs[i-1]["actual_physics_frame"]==1 for i in range(1,len(fs))) and all(abs(f["actual_time_scale"]-1)<1e-5 for f in fs),"actual contiguous source natural manual run")
    trace=[r for p in sorted(root.glob("runtime*.jsonl")) for r in rows(p)]
    l=[r for r in trace if r["event"]=="launch" and r["data"].get("career_tire_id")==tire and r["data"].get("career_mode")==3 and r["data"].get("stage")==0]
    need(len(l)==1 and abs(l[0]["data"]["speed"]-speed)<1e-4 and l[0]["data"]["aim"]==0 and l[0]["data"]["career_fitting"]=="stock","actual one original source launch trace, stock fitting")
    named=[]
    for c in contacts:
        if c["id"] not in COLLAR:continue
        h=c["source_accepted"]
        hits=[r for r in trace if r["event"]=="career_hit" and r["data"].get("target")==c["id"] and r["data"].get("career_tire_id")==tire and r["data"].get("career_mode")==3]
        need(len(hits)==1,"actual unique accepted source trace "+c["id"])
        hit=hits[0];x=hit["data"]
        need(abs(hit["physics_tick"]-c["actual_engine_physics_frame"])<=2 and x["category"]==h["category"] and abs(x["speed_mps"]-h["speed_mps"])<.001 and abs(x["evidence_ns"]-h["evidence_ns"])<.001 and h["evidence_ns"]>0,"actual accepted source physical contact linkage "+c["id"])
        frags=[d["actual_fragment_witnesses"][k] for k in c["new_physical_fragment_ids"]]
        need(all(z["created_for"]==c["id"] and z["actual_spawn_tick"]==c["tick"] for z in frags),"actual source physical fragment association")
        max_speed=max((z["peak_speed_mps"] for z in frags),default=0.)
        max_disp=max((z["peak_displacement_m"] for z in frags),default=0.)
        physical_break=False;classification="actual source accepted contact, not qualified break"
        if not COLLAR[c["id"]]:
            matches=[r["data"] for r in trace if r["event"]=="career_light_carton_impact" and r["data"].get("target")==c["id"] and r["data"].get("career_tire_id")==tire]
            for m in matches:
                if m.get("direct") and m.get("evidence_type")=="solver_manifold" and x["evidence_type"]=="solver_manifold" and abs(m["impact_impulse_ns"]-h["evidence_ns"])<.001 and abs(m["fragment_mass_kg"]-.18)<.001 and m["fragment_release_energy_j"]>0 and m["fragment_momentum_error_ns"]<.01 and c["actual_source_target"].get("broken") and h["category"]=="BROKEN TARGET" and len(frags)>=6 and max_speed>1 and max_disp>.5:
                    physical_break=True;classification="actual direct Jolt solver light carton fracture and released physical panels";break
        else:
            releases=[r["data"] for r in trace if r["event"]=="regional_prop_release" and r["data"].get("target")==c["id"] and r["data"].get("target_type")==COLLAR[c["id"]]]
            finite=[r["data"] for r in trace if r["event"]=="career_finite_prop_impact" and r["data"].get("target")==c["id"]]
            if releases and finite and any(r["pieces"]>0 and r["released_kg"]>0 for r in releases) and any(math.sqrt(sum(v*v for v in m["impulse"]))>0 and m.get("source_actor")=="RollingTire" for m in finite) and c["actual_source_target"].get("broken") and h["category"]=="BROKEN TARGET" and frags and max_speed>1 and max_disp>.5:
                physical_break=True;classification="actual native game finite-momentum prop break and physical release (not a measured Jolt impulse)"
        named.append({**c,"actual_trace_evidence_type":x["evidence_type"],"actual_trace":x,"actual_physical_break":physical_break,"actual_break_classification":classification,"actual_physical_fragment_count":len(frags),"actual_fragment_peak_speed_mps":max_speed,"actual_fragment_peak_displacement_m":max_disp})
    windows=[]
    for i,first in enumerate(named):
        for second in named[i+1:]:
            if not first["actual_physical_break"] or not second["actual_physical_break"] or bool(COLLAR[first["id"]])==bool(COLLAR[second["id"]]):continue
            start=first["tick"]-60
            end=min(start+599,len(fs))
            if start<1 or end-start+1<360 or second["tick"]+60>end:continue
            win=fs[start-1:end]
            fast=max(f["speed_mps"] for f in win);sustained=longest(win);after=fs[second["tick"]+59]["speed_mps"]
            close=sum(f["camera"]["subject_distance_m"]<=15 and f["camera"]["actual_subject_center_in_frustum"] and f["camera"]["actual_terrain_sight_clear"] and f["camera"]["actual_tire_ring_height_ratio"]>=.07 and f["camera"]["manual"]==(8 if cam=="skate" else 7) for f in win)
            pair=[]
            for e in (first,second):
                sub=fs[max(0,e["tick"]-25):min(len(fs),e["tick"]+12)]
                pair.append(sum(f["camera"]["actual_subject_center_in_frustum"] and f["camera"]["subject_distance_m"]<=15 and f["camera"]["actual_targets"].get(e["id"],{}).get("actual_target_center_in_frustum",False) for f in sub))
            physical=fast>=20 and sustained>=240 and after>=12
            camera_ready=close>=.70*len(win) and min(pair)>=6
            windows.append({"actual_start_tick":start,"actual_end_tick":end,"actual_seconds":len(win)/120,"actual_two_contacts":[first["id"],second["id"]],"actual_peak_speed_mps":fast,"actual_consecutive_speed_at_least_15mps_ticks":sustained,"actual_speed_half_second_after_second_mps":after,"actual_source_close_visible_ticks":close,"actual_source_pair_visible_ticks":pair,"physical_hero_gate":physical,"camera_source_gate":camera_ready,"actual_headless_only":True})
    closest={}
    for target in setup["actual_catalog"]:
        closest[target["id"]]=min(math.hypot(f["position"][0]-target["position"][0],f["position"][2]-target["position"][2]) for f in fs)
    result={"actual_tire":tire,"actual_camera":cam,"actual_source_rows":len(fs),"actual_peak_speed_mps":max(f["speed_mps"] for f in fs),"actual_final_path_m":fs[-1]["path"],"actual_named_contacts":named,"actual_measured_closest_horizontal_m":closest,"actual_natural_state":d["actual_natural_state"],"actual_qualified_windows":[w for w in windows if w["physical_hero_gate"] and w["camera_source_gate"]],"actual_all_candidate_windows":windows,"actual_native_raster_proven":False}
    return result,setup,fs
result={};qualified=[];errors=[]
for tire in ("ultra_mining_truck","monster_truck"):
    arms={}
    for cam in ("skate","formation"):
        try:
            r,s,fs=arm(a.raw/f"{tire}-{cam}",tire,cam)
            result[f"{tire}-{cam}"]=r;arms[cam]=(r,s,fs)
        except Exception as e:errors.append(f"{tire}-{cam}: {e}")
    if len(arms)==2:
        x,y=arms["skate"],arms["formation"]
        s0={k:v for k,v in x[1].items() if k!="actual_camera_manual"};s1={k:v for k,v in y[1].items() if k!="actual_camera_manual"}
        parity=equal(s0,s1) and equal(clean_physical(x[2]),clean_physical(y[2]))
        result[f"{tire}-physical_camera_parity"]={"actual_same_legal_source_physics":parity}
        if parity and x[0]["actual_qualified_windows"] and y[0]["actual_qualified_windows"]:qualified.append(tire)
if not qualified:errors.append("no predeclared real two-distinct-break sustained-speed source route qualified both actual cameras")
out={"acceptance":not errors and bool(qualified),"actual_source_routes":result,"actual_qualified_tires":qualified,"native_raster_proven":False,"public_media_eligible":False,"errors":errors}
print(json.dumps(out,indent=2,allow_nan=False));sys.exit(not out["acceptance"])
