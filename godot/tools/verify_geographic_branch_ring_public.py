#!/usr/bin/env python3
"""Independent real public geographic branch source route parity; never native visual proof."""
import argparse,json,math,pathlib,sys
p=argparse.ArgumentParser();p.add_argument("root",type=pathlib.Path);a=p.parse_args()
def unique(rows):
    out={}
    for k,v in rows:
        if k in out:raise ValueError("duplicate key "+k)
        out[k]=v
    return out
def load(p):return json.loads(p.read_text(),object_pairs_hook=unique,parse_constant=lambda k:(_ for _ in ()).throw(ValueError(k)))
errors=[];reports={}
def need(v,n):
    if not v:raise ValueError(n)
def equal(a,b):
    if isinstance(a,(int,float)) and not isinstance(a,bool) and isinstance(b,(int,float)) and not isinstance(b,bool):
        return math.isfinite(a) and math.isfinite(b) and abs(a-b)<=1e-4
    if type(a)!=type(b):return False
    if isinstance(a,list):return len(a)==len(b) and all(equal(x,y) for x,y in zip(a,b))
    if isinstance(a,dict):return a.keys()==b.keys() and all(equal(a[k],b[k]) for k in a)
    return a==b
for stage in (4,5):
    rows={}
    try:
        for arm in ("stock","positive","negative"):
            d=load(a.root/f"stage-{stage}-{arm}"/"actual-public-branch.json")
            positive=arm=="positive"
            need(d["actual_public_source_route"] and d["headless_only"] and not d["native_raster_proven"] and d["stage_index"]==stage and d["branch_expected"]==positive and not d["errors"],"actual complete legal source route")
            need(d["saved_after"]==d["saved_before"] and d["actual_launch"]["recordless"],"ordinary career save unchanged")
            seq=d["selected_branch"]["sequence"];gate=[x for x in d["events"] if x["event"]=="trick_gate" and x["data"]["sequence"]==seq]
            chain=[x for x in d["events"] if x["event"]=="route_ring_chain" and x["data"]["sequence"]==seq]
            if positive:need([x["data"]["index"] for x in gate]==[0,1,2] and all(x["data"]["points"]==250 for x in gate) and len(chain)==1 and chain[0]["data"]["points"]==350,"actual real ordered branch 1100 total")
            else:need(not gate and not chain,"stock/negative no added rings")
            actual_sum=sum(x["data"].get("base_points",0) if x["event"]=="physical_target_hit" else x["data"].get("points",0) if x["event"]=="ledger_reward" else 0 for x in d["events"])
            need(actual_sum==d["actual_final_score"],"source score event conservation")
            rows[arm]=d
        base=rows["stock"];pos=rows["positive"];neg=rows["negative"]
        def physics(d):
            f=d["frames"];need(len(f)>=60,"actual uninterrupted meaningful physical observation")
            return [{**{k:x[k] for k in ("pose","velocity","spin","state","actual_hit_count")},"relative_tick":x["tick"]-f[0]["tick"]} for x in f]
        def hits(d):return [{k:v for k,v in x["data"].items() if k!="score"} for x in d["events"] if x["event"]=="physical_target_hit"]
        def launch(d):return {k:v for k,v in d["actual_launch"].items() if k!="status_before"}
        for r in (pos,neg):
            need(r["actual_layout"]==base["actual_layout"] and r["selected_branch"]==base["selected_branch"],"same independent measured branch location across arms")
            need(equal(launch(r),launch(base)) and equal(physics(r),physics(base)) and equal(hits(r),hits(base)) and sorted(r["actual_hit_ids"])==sorted(base["actual_hit_ids"]) and r["actual_state"]==base["actual_state"],"same actual legal launch and physical body/target/end state; branch pickups no physical collider or hit quota")
        need(pos["actual_final_score"]-base["actual_final_score"]==1100 and neg["actual_final_score"]==base["actual_final_score"],"only actual branch style score changes")
        reports[str(stage)]={"same_actual_physics_rows":len(base["frames"]),"actual_branch":pos["selected_branch"]["sequence"],"branch_style_points":1100,"original_final_score":base["actual_final_score"],"positive_final_score":pos["actual_final_score"],"actual_state":pos["actual_state"]}
    except Exception as e:errors.append(str(stage)+": "+str(e))
result={"acceptance":not errors and len(reports)==2,"actual_public_headless_routes":reports,"native_raster_proven":False,"public_media_eligible":False,"errors":errors}
print(json.dumps(result,indent=2,allow_nan=False));sys.exit(not result["acceptance"])
