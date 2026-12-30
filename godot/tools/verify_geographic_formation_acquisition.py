#!/usr/bin/env python3
"""Independent actual native-headless geographic Formation source parity; no raster qualification."""
import argparse,pathlib,json,math,sys
p=argparse.ArgumentParser();p.add_argument("raw",type=pathlib.Path);a=p.parse_args()
def unique(rows):
    out={}
    for k,v in rows:
        if k in out:raise ValueError("duplicate key "+k)
        out[k]=v
    return out
def load(p):return json.loads(p.read_text(),object_pairs_hook=unique,parse_constant=lambda k:(_ for _ in ()).throw(ValueError(k)))
def need(v,n):
    if not v:raise ValueError(n)
def equal(a,b):
    if isinstance(a,(int,float)) and not isinstance(a,bool) and isinstance(b,(int,float)) and not isinstance(b,bool):
        return math.isfinite(a) and math.isfinite(b) and abs(a-b)<=1e-4
    if type(a)!=type(b):return False
    if isinstance(a,list):return len(a)==len(b) and all(equal(x,y) for x,y in zip(a,b))
    if isinstance(a,dict):return a.keys()==b.keys() and all(equal(a[k],b[k]) for k in a)
    return a==b
def source_rows(d):
    fs=d["actual_rows"]
    need(len(fs)==361 and [r["relative_solver_update"] for r in fs]==list(range(361)),"actual full initial and all 360 integrated source rows")
    need(all(r["deformation"]["updates"]==d["actual_source_launch"]["deformation_update_at_launch"]+i for i,r in enumerate(fs)),"actual source integration counter identity")
    need(all(fs[i]["tick"]-fs[i-1]["tick"]==1 for i in range(2,len(fs))),"actual contiguous post-integrate solver clock")
    need(fs[1]["tick"]-fs[0]["tick"] in (0,1,2) and all(fs[i]["process_frame"]>=fs[i-1]["process_frame"] for i in range(1,len(fs))),"actual initial signal phase and monotonic process clock")
    return [{**{k:v for k,v in r.items() if k not in ("tick","process_frame","camera")},"integrated_relative_tick":r["tick"]-fs[1]["tick"] if i else None} for i,r in enumerate(fs)]
errors=[];reports={}
for stage in (4,5):
    try:
        by={}
        for arm in ("stock","positive","negative","comfort","late"):
            d=load(a.raw/f"stage-{stage}-{arm}"/"actual-geographic-formation.json")
            need(d["stage"]==stage and d["arm"]==arm and d["headless_only"] and not d["native_raster_proven"] and not d["errors"] and d["actual_save_before"]==d["actual_save_after"],"actual complete real source gate "+arm)
            f=d["actual_acquisition"];fs=d["actual_rows"]
            need(len(fs)==361 and f["mount_count"]==int(arm=="positive") and f["mounted"]==(arm=="positive") and not f["pending"] and all(r["camera"]["acquisition"]["mount_count"] in (0,int(arm=="positive")) for r in fs),"actual one-time or stock/negative/comfort/late no-op "+arm)
            need(all(abs(r["time_scale"]-1)<1e-5 for r in fs),"actual same timeline "+arm)
            by[arm]=d
        base=by["stock"]
        for arm,d in by.items():
            need(equal(d["actual_source_launch"],base["actual_source_launch"]) and equal(source_rows(d),source_rows(base)) and equal(d["actual_hit"],base["actual_hit"]) and d["actual_score"]==base["actual_score"] and sorted(d["actual_hits"])==sorted(base["actual_hits"]),"actual same source body, target, deformation, score, event and timing "+arm)
        pos=by["positive"]["actual_acquisition"];fs=by["positive"]["actual_rows"]
        need(pos["old_distance"]>pos["new_distance"]*1.75,"actual large stale source camera acquires")
        reports[str(stage)]={"actual_source_physics_rows":len(fs),"actual_source_accepted_hit":base["actual_hit"],"actual_acquisition":pos,"actual_positive_clear_full_frames":sum(r["camera"]["clear"] and r["camera"]["full"] and r["camera"]["height_ratio"]>=.09 for r in fs)}
    except Exception as e:errors.append(str(stage)+": "+str(e))
result={"acceptance":not errors and len(reports)==2,"actual_source_reports":reports,"native_raster_proven":False,"public_media_eligible":False,"errors":errors}
print(json.dumps(result,indent=2,allow_nan=False));sys.exit(not result["acceptance"])
