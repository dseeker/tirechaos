#!/usr/bin/env python3
"""Independent real source Skate fixed-eye and prop-aware framing qualification; current mesh rest only."""
import argparse,pathlib,json,math,statistics,sys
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
def source(d):
    fs=[x["physical"] for x in d["actual_rows"]]
    need([r["tick"] for r in fs]==list(range(1,len(fs)+1)),"actual uninterrupted game solver ticks")
    return [{**{k:v for k,v in r.items() if k not in ("actual_physics_frame","actual_process_frame")},"relative_engine_physics":r["actual_physics_frame"]-fs[0]["actual_physics_frame"],"relative_engine_process":r["actual_process_frame"]-fs[0]["actual_process_frame"]} for r in fs]
def stats(d):
    fs=[r["camera"] for r in d["actual_rows"] if r["camera"]["actual_skate_active"]]
    need(len(fs)>=64,"actual original active Skate observed")
    late=fs[len(fs)//3:]
    return {"actual_skate_frames":len(fs),"actual_late_distance_m":statistics.median(c["actual_distance_m"] for c in late),"actual_late_height_ratio":statistics.median(c["actual_ring_bound_height"] for c in late),"actual_center_and_upper_clear_fraction":sum(c["actual_sight"]["actual_center_prop_ray_clear"] and c["actual_sight"]["actual_upper_prop_ray_clear"] for c in fs)/len(fs),"actual_max_azimuth_changes":max(c["actual_action"]["azimuth_changes"] for c in fs),"actual_max_emergency_cuts":max(c["actual_skate"].get("emergency_cuts",0) for c in fs),"actual_rest_mesh_samples":[c["actual_rest_mesh"] for c in fs if c["actual_rest_mesh"]]}
# A separate predeclared natural occluder route. Original 15-arm strict RED
# stays recorded; this cannot reclassify the old routes as qualified.
results={};errors=[]
try:
    by={}
    for arm in ("stock","positive","negative","comfort-stock","comfort"):
        d=load(a.raw/f"child-occlusion-{arm}"/"actual-skate-action.json")
        need(d["route"]=="child-occlusion" and d["arm"]==arm and d["headless_only"] and not d["native_shader_or_raster_proven"] and not d["errors"] and d["actual_save_before"]==d["actual_save_after"],"actual complete real predeclared original route "+arm)
        need(len(d["actual_rows"])==240,"actual all bounded solver ticks")
        t=d["actual_named_target"]
        need(t["id"]=="B0-SITE-88" and t["kind"]==6 and t["foreground"] and t["authored_seed"]==[4.,7.8] and t["layer"]==2 and equal(t["box_size"],[.5,.85,1.21]) and math.dist(t["graze_origin"],t["authored_ground_pose"])<.005,"actual named original scene target collider/geometry")
        launch=d["actual_source_launch"]
        need(launch["tire"]=="child_bike" and launch["confirm_presses"]==1 and launch["recordless"] and launch["power"]==4 and launch["aim"]==0 and equal(launch["actual_body"]["pose"]["origin"][0],6) and equal(launch["actual_body"]["pose"]["origin"][2],5),"actual predeclared correct original public launch")
        by[arm]=d
    for arm,base_arm in (("positive","stock"),("negative","stock"),("comfort","comfort-stock")):
        d,b=by[arm],by[base_arm]
        need(d["actual_named_target"]==b["actual_named_target"] and d["actual_source_launch"]==b["actual_source_launch"] and source(d)==source(b),"actual exact matched original source body/target/debris/deformation/score/time/audio/world "+arm)
    for arm,base_arm in (("negative","stock"),("comfort","comfort-stock")):
        for x,y in zip(by[arm]["actual_rows"],by[base_arm]["actual_rows"]):
            aa={k:v for k,v in x["camera"].items() if k!="actual_action"};bb={k:v for k,v in y["camera"].items() if k!="actual_action"}
            need(equal(aa,bb),"actual explicit negative/comfort original camera")
    s={k:stats(v) for k,v in by.items()}
    pos,stock=s["positive"],s["stock"]
    need(pos["actual_max_emergency_cuts"]<=stock["actual_max_emergency_cuts"]+1,"actual no additional repetitive physical emergency cuts")
    def clear(ray):return ray["actual_center_prop_ray_clear"] and ray["actual_upper_prop_ray_clear"]
    def named(ray):return ray["actual_center_is_named_occluder"] or ray["actual_upper_is_named_occluder"]
    c=[r["camera"] for r in by["positive"]["actual_rows"]]
    b=[r["camera"] for r in by["stock"]["actual_rows"]]
    streak=longest=0;named_ticks=[];switch_ticks=[];observed_improvement=[]
    for i,(p0,s0) in enumerate(zip(c,b)):
        if named(p0["actual_source_base_sight"]):
            streak+=1;longest=max(longest,streak);named_ticks.append(i+1)
        else:streak=0
        if p0["actual_action"]["azimuth_changes"]>0 and abs(p0["actual_action"]["desired_turn_deg"])>.01:
            switch_ticks.append(i+1)
            if named(p0["actual_source_base_sight"]) and clear(p0["actual_source_chosen_sight"]) and clear(p0["actual_sight"]) and named(s0["actual_sight"]):
                observed_improvement.append(i+1)
    results={"actual_source_results":s,"actual_named_base_blocked_ticks":named_ticks,"actual_named_base_blocked_consecutive":longest,"actual_changed_azimuth_ticks":switch_ticks,"actual_named_stock_occluded_positive_clear_ticks":observed_improvement}
    need(longest>=15,"actual sustained named source obstruction for at least 0.12s")
    need(pos["actual_max_azimuth_changes"]>0 and switch_ticks,"actual controller genuine hysteresis changed desired azimuth")
    need(observed_improvement and pos["actual_center_and_upper_clear_fraction"]>stock["actual_center_and_upper_clear_fraction"],"actual named prop sight improved on resulting real camera over stock; strict original mechanism requirement")
except Exception as e:errors.append(str(e))
result={"acceptance":not errors,"actual_source_results":results,"native_raster_proven":False,"public_media_eligible":False,"errors":errors}
print(json.dumps(result,indent=2,allow_nan=False));sys.exit(not result["acceptance"])
