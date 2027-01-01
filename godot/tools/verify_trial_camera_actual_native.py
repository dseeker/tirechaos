#!/usr/bin/env python3
"""Independent actual native Bowling/Curling camera source comparison.

Lane and high-eye are distinct exact runtime candidates. No rendered
quality acceptance or full GPU visibility assertion from sample LOS.
"""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from PIL import Image

def sha(path):return hashlib.sha256(path.read_bytes()).hexdigest()
def load(path):return json.loads((path/"report.json").read_text())
def raw(path):return [json.loads(l) for l in path.read_text().splitlines() if l]
def no_wall(row):return {k:v for k,v in row.items() if k not in ("monotonic_usec","raw_monotonic_usec")}
def invariant(r):return {k:v for k,v in r.items() if k not in ("pose","actual_rig","actual_geometry")}
def crop(im,box,vp):
    x,y,w,h=box;vx,vy,vw,vh=vp
    return im[max(0,int(np.ceil((y-vy)/vh*im.shape[0]))+1):min(im.shape[0],int(np.floor((y+h-vy)/vh*im.shape[0]))-1),max(0,int(np.ceil((x-vx)/vw*im.shape[1]))+1):min(im.shape[1],int(np.floor((x+w-vx)/vw*im.shape[1]))-1)]
def main():
    p=argparse.ArgumentParser()
    p.add_argument("--root",type=Path,required=True)
    p.add_argument("--source",required=True)
    p.add_argument("--kind",choices=("lane","high-eye"),required=True)
    p.add_argument("--output",type=Path,required=True)
    a=p.parse_args()
    checks=[];obs=[]
    def ck(ok,label):checks.append({"ok":bool(ok),"label":label})
    arms=("stock","negative","positive")
    for mode in ("tire_bowling","tire_curling"):
        paths={arm:a.root/mode/arm for arm in arms}
        r={arm:load(paths[arm]) for arm in arms}
        controls=("keyboard_power","comfort_on","comfort_off","formation","chase","skate","lens_off","lens_on")
        for arm,d in r.items():
            ck(d["source"]==a.source and d["kind"]==a.kind and d["mode"]==mode and d["arm"]==arm and d["renderer"]=="forward_plus" and d["failed"]==0 and d["raw_rows"][-1]["state"]==2,f"{mode}/{arm}: exact actual ordinary full native driver and natural RESULT")
            ck(all(d["control_receipts"].get(k) is True for k in controls),f"{mode}/{arm}: actual rolling controls")
            ck(raw(paths[arm]/"partial-raw.jsonl")==d["raw_rows"] and raw(paths[arm]/"partial-frames.jsonl")==d["frames"],f"{mode}/{arm}: complete durable original rows/frames exact")
            events=raw(paths[arm]/"trace.jsonl")
            ck(events[0]["event"]=="session_start" and events[-1]["event"]=="session_end",f"{mode}/{arm}: original raw actual source trace lifecycle")
            fragment=raw(paths[arm]/"trace.fragment-callback-order.jsonl")
            ck(fragment[0]["event"]=="session_start" and fragment[-1]["event"]=="session_end",f"{mode}/{arm}: complete original fragment raw arrival lifecycle")
            for f in d["frames"]:
                path=paths[arm]/(f["label"]+".png")
                with Image.open(path) as im:ck(im.size==tuple(f["size"]) and im.width>=1280 and im.height>=720 and sha(path)==f["sha256"],f"{mode}/{arm}/{f['label']}: actual original native size/hash")
        s=r["stock"];n=r["negative"];q=r["positive"]
        ck(s["raw_rows"]==n["raw_rows"],f"{mode}: stock/negative exact actual full camera/rig/physics/HUD")
        ck([invariant(x) for x in s["raw_rows"]]==[invariant(x) for x in q["raw_rows"]],f"{mode}: positive exact actual bodies/score/controls/FOV/projection/HUD; intentional camera pose separate")
        stock_events=[no_wall(x) for x in raw(paths["stock"]/"trace.jsonl")]
        for arm in ("negative","positive"):
            ck(stock_events==[no_wall(x) for x in raw(paths[arm]/"trace.jsonl")],f"{mode}/{arm}: exact source raw event order and payload except wall timestamp")
            ck([no_wall(x) for x in raw(paths["stock"]/"trace.fragment-callback-order.jsonl")]==[no_wall(x) for x in raw(paths[arm]/"trace.fragment-callback-order.jsonl")],f"{mode}/{arm}: exact original fragment raw arrival order")
        early=[x for x in q["raw_rows"] if x["state"]==1 and x["tick"]<=155 and x["actual_geometry"]["actual_skate"]]
        ck(len(early)==q["early_rows"]==155 and all(x["actual_geometry"]["external_los"]["clear"] and x["actual_geometry"]["full_projected_cylinder"] and x["actual_geometry"]["actual_camera_sphere_clear"] and x["actual_rig"]["emergency_cuts"]==0 for x in early),f"{mode}: actual early whole projected cylinder and sampled external physical/lip visibility, sphere, no cut")
        steps=[x["actual_rig"].get("camera_step_m",0) for x in early]
        bounds=[max(.14,(math_speed(x["tire"]["vel"])+9)/120)+.16 for x in early]
        ck(all(x<=y for x,y in zip(steps,bounds)) and q["early_excess_steps"]==0,f"{mode}: strict unchanged actual camera step bound")
        if a.kind=="lane":
            ck(s["early_blocked"]>0 and n["early_blocked"]==s["early_blocked"] and q["early_blocked"]==0 and q["supported_early"]>100,f"{mode}: real default lip occlusion removed by actual supported legacy operator")
        else:
            ck(q["actual_affected_feed_rows"]>0 and q["early_excess_steps"]==0,f"{mode}: actual initial positive terrain feed correction")
            if mode=="tire_bowling":ck(s["early_excess_steps"]>0 and n["early_excess_steps"]==s["early_excess_steps"],f"{mode}: actual inherited initial excessive step reproduced in stock/negative; not waived")
        full_stats={}
        for arm,d in r.items():
            rolling=[x for x in d["raw_rows"] if x["actual_geometry"]["actual_skate"]]
            full_stats[arm]={"frames":len(rolling),"unsafe_sphere":sum(not x["actual_geometry"]["actual_camera_sphere_clear"] for x in rolling),"unframed":sum(not x["actual_geometry"]["full_projected_cylinder"] for x in rolling),"external_physical_blocked_frames":sum(x["actual_geometry"]["external_los"]["physical_blocked"]>0 for x in rolling),"external_lip_blocked_frames":sum(x["actual_geometry"]["external_los"]["lip_blocked"]>0 for x in rolling),"emergency_cuts_max":max(x["actual_rig"].get("emergency_cuts",0) for x in rolling)}
        ck(all(full_stats["positive"][k]<=full_stats["stock"][k] for k in ("unsafe_sphere","unframed","emergency_cuts_max")),f"{mode}: no full actual rolling camera geometry/cut regression beyond early scoped correction")
        frames={arm:{f["label"]:f for f in r[arm]["frames"]} for arm in arms}
        for label in ("00-ready","00a-initial-20t","01-rolling","02-rolling-later","03-comfort","04-comfort-restored","05-result","06-reset"):
            fs=[frames[arm][label] for arm in arms]
            imgs=[np.asarray(Image.open(paths[arm]/(label+".png")).convert("RGB")) for arm in arms]
            ck(all(invariant(f["row"])==invariant(fs[0]["row"]) for f in fs),f"{mode}/{label}: exact actual frozen source state/physical/HUD")
            ck(all(f["opaque_hud_regions"]==fs[0]["opaque_hud_regions"] for f in fs),f"{mode}/{label}: actual opaque HUD native region identity")
            for h in fs[0]["opaque_hud_regions"]:
                patches=[crop(i,h["rect"],fs[0]["viewport"]) for i in imgs]
                ck(all(np.array_equal(patches[0],x) for x in patches),f"{mode}/{label}: exact actual opaque HUD pixels")
        obs.append({"mode":mode,"stock_early_blocked":s["early_blocked"],"positive_early_blocked":q["early_blocked"],"stock_early_excess_steps":s["early_excess_steps"],"positive_early_excess_steps":q["early_excess_steps"],"actual_positive_max_early_step_m":max(steps),"positive_source_ground_supported_rows":q["supported_early"],"actual_natural_result":q["raw_rows"][-1]["result"],"full_actual_rolling_camera_geometry":full_stats,"editorial":"Actual original PNG review required; no claimed complete GPU visibility"})
    result={"checks":checks,"observations":obs,"failed":sum(not x["ok"] for x in checks),"editorial_status":"REVIEW_REQUIRED; software-native genuine actual route originals; no hardware GPU/marketing claim"}
    a.output.write_text(json.dumps(result,indent=2)+"\n")
    print("TRIAL_CAMERA_ACTUAL",len(checks)-result["failed"],"/",len(checks))
    return bool(result["failed"])
def math_speed(v):return sum(float(x)**2 for x in v)**.5
if __name__=="__main__":raise SystemExit(main())
