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
results={};errors=[];obstacle_evidence=False
for route in ("child-free","giant-free","child-impact"):
    try:
        by={}
        for arm in ("stock","positive","negative","comfort-stock","comfort"):
            d=load(a.raw/f"{route}-{arm}"/"actual-skate-action.json")
            need(d["route"]==route and d["arm"]==arm and d["headless_only"] and not d["native_shader_or_raster_proven"] and not d["errors"] and d["actual_save_before"]==d["actual_save_after"],"actual complete original source route "+arm)
            need(len(d["actual_rows"])==(650 if route=="child-impact" else 180),"actual complete bounded real body route")
            by[arm]=d
        for arm,base_arm in (("positive","stock"),("negative","stock"),("comfort","comfort-stock")):
            d,b=by[arm],by[base_arm]
            need(equal(d["actual_source_launch"],b["actual_source_launch"]) and equal(source(d),source(b)),"actual matched original launch/body/target/debris/deformation/score/time/audio/world source "+arm)
        for arm,base_arm in (("negative","stock"),("comfort","comfort-stock")):
            # Positive request with Reduce Motion is intentionally stock,
            # including exact real transforms; requested bit is diagnostic.
            for x,y in zip(by[arm]["actual_rows"],by[base_arm]["actual_rows"]):
                a0,b0=x["camera"],y["camera"]
                aa={k:v for k,v in a0.items() if k!="actual_action"};bb={k:v for k,v in b0.items() if k!="actual_action"}
                need(equal(aa,bb),"actual explicit negative or comfort retains exact original camera")
        s={k:stats(v) for k,v in by.items()}
        pos,stock=s["positive"],s["stock"]
        need(pos["actual_max_emergency_cuts"]<=stock["actual_max_emergency_cuts"]+1,"actual no additional repetitive physical emergency cuts")
        if route!="child-impact":
            need(pos["actual_late_distance_m"]<=stock["actual_late_distance_m"]*.88 and pos["actual_late_height_ratio"]>=stock["actual_late_height_ratio"]*1.10,"actual physically closer fixed mount with more visible tire scale")
        if route=="giant-free":
            need(pos["actual_rest_mesh_samples"] and all(r["source_vertex_count"]>=1000 and r["actual_rest_only"] and r["actual_rest_outside_vertices"]==r["actual_rest_near_vertices"]==0 for r in pos["actual_rest_mesh_samples"]),"actual source giant full rest geometry, native moving shader still pending")
        if route in ("child-free","child-impact"):
            need(pos["actual_center_and_upper_clear_fraction"]>=stock["actual_center_and_upper_clear_fraction"]-.02,"actual prop-aware sight must not materially worsen")
            if pos["actual_max_azimuth_changes"]>0 and pos["actual_center_and_upper_clear_fraction"]>stock["actual_center_and_upper_clear_fraction"]:obstacle_evidence=True
        results[route]=s
    except Exception as e:errors.append(route+": "+str(e))
need_improvement=obstacle_evidence
if not need_improvement:errors.append("no genuinely observed improved center and upper prop sight with actual source azimuth change yet")
result={"acceptance":not errors and len(results)==3,"actual_source_results":results,"actual_prop_sight_improvement":obstacle_evidence,"native_shader_or_raster_proven":False,"public_media_eligible":False,"errors":errors}
print(json.dumps(result,indent=2,allow_nan=False));sys.exit(not result["acceptance"])
