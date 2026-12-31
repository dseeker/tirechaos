#!/usr/bin/env python3
"""Read-only extended actual Ireland route witness. No synthetic/teleport samples."""
from __future__ import annotations
import argparse, json, math, pathlib, statistics, sys
HEADINGS=(-25,0,25)
EPS=0.035
MIN_EPISODE_S=.6
# Exclude real impacts, water transitions and scripted motion bonuses from
# simple terrain/speed correlation. Even a clean correlation is not proof
# that gravity alone caused every measured acceleration.
DISTURBANCE={"career_hit","scenery_contact","wildlife_momentum","water_entry","water_exit","water_spray","impact_spectacle","powerup_activated","powerup_effect","airborne_contact"}
def need(ok,msg):
    if not ok:raise ValueError(msg)
def finite(*x):return all(isinstance(v,(int,float)) and not isinstance(v,bool) and math.isfinite(v) for v in x)
def vec(x):return isinstance(x,list) and len(x)==3 and finite(*x)
def near(a,b,tol=1e-5):return finite(a,b) and abs(a-b)<=tol
def unique(pairs):
    out={}
    for k,v in pairs:
        if k in out:raise ValueError("duplicate key "+k)
        out[k]=v
    return out
def decode(s):
    return json.loads(s,object_pairs_hook=unique,parse_constant=lambda k:(_ for _ in ()).throw(ValueError(k)))
def pct(values,p):
    return sorted(values)[math.ceil(p*len(values))-1] if values else None
def episodes(rows,disturbance):
    out=[]
    group=[]
    prevsign=0
    def close():
        nonlocal group
        if group and group[-1]["solver_s"]-group[0]["solver_s"]>=MIN_EPISODE_S-1e-6:
            a,b=group[0],group[-1];median=statistics.median(x["physical_grade_along_travel"] for x in group)
            clean=not any(a["solver_s"]-.25<=t<=b["solver_s"]+.25 for t in disturbance)
            delta=b["horizontal_speed_mps"]-a["horizontal_speed_mps"]
            grade_resp=(delta>0.15 if median<0 else delta<-.15)
            out.append({"kind":"uphill" if median>0 else "downhill","start_s":a["solver_s"],"end_s":b["solver_s"],"seconds":b["solver_s"]-a["solver_s"],"count":len(group),"median_grade":median,"min_grade":min(x["physical_grade_along_travel"] for x in group),"max_grade":max(x["physical_grade_along_travel"] for x in group),"start_m":a["position"],"end_m":b["position"],"ground_y_delta_m":b["physical_ground_y"]-a["physical_ground_y"],"horizontal_speed_delta_mps":delta,"undisturbed_nearby_trace":clean,"expected_signed_speed_response":grade_resp})
        group=[]
    for r in rows:
        g=r["physical_grade_along_travel"]
        eligible=r["supported_body"] and r["physical_ground_ray"] and g is not None and r["horizontal_speed_mps"]>=.5 and abs(g)>=EPS
        if not eligible:
            if group and r["solver_s"]-group[-1]["solver_s"]>.31:close();prevsign=0
            continue
        sign=1 if g>0 else -1
        if group and (sign!=prevsign or r["solver_s"]-group[-1]["solver_s"]>.31):close()
        group.append(r);prevsign=sign
    close()
    return out
def arm_read(path,arm,power,heading):
    need((path/"exit").read_text().strip()=="0","actual driver rc")
    log=(path/"run.log").read_text(errors="replace")
    need(not any(x in log for x in ("SCRIPT ERROR:","Parse Error:","Invalid call.","Invalid access to property","ERROR: Method/function failed")),"runtime script error")
    matches=[decode(x.split("IRISH_EXTENDED_ROUTE ",1)[1]) for x in log.splitlines() if x.startswith("IRISH_EXTENDED_ROUTE ")]
    need(len(matches)==1,"one actual driver receipt")
    d=matches[0]
    need(d["schema"]==1 and d["arm"]==arm and d["heading"]==heading and d["power"]==power and d["rolling_active"] is (arm=="positive") and d["flat_active"] is (arm=="positive") and d["failures"]==0,"actual requested arm, whole meadow state and route identity")
    need(d["save_before"]=="absent" and d["physics_hz"]==120 and d["sample_ticks"]==12 and d["max_solver_seconds"]==75,"fresh profile and actual nominal solver sampling")
    need(finite(d["chosen_power_mps"],d["power_min_mps"],d["power_max_mps"],d["mass_kg"],d["radius_m"],d["runner_wall_s"]) and .1<d["radius_m"]<.4 and abs(d["mass_kg"]-.36)<1e-4,"real stock starter");
    chosen=d["chosen_power_mps"]
    need(d["power_min_mps"]<=chosen<=d["power_max_mps"] and (near(chosen,12) if power=="default" else chosen>12 and near(chosen,d["power_max_mps"])),"real legal selected power from visible Range")
    trace=[decode(line) for line in (path/"trace.jsonl").read_text().splitlines() if line.strip()]
    need(trace and trace[0]["event"]=="session_start" and trace[-1]["event"]=="session_end" and all(x["seq"]==i+1 for i,x in enumerate(trace)) and all(a["physics_tick"]<=b["physics_tick"] for a,b in zip(trace,trace[1:])),"complete sequential actual trace")
    launches=[x for x in trace if x["event"]=="launch"]
    need(len(launches)==1,"exactly one natural launch")
    launch=launches[0];ld=launch["data"];begin=launch["physics_tick"]
    need(ld["stage"]==0 and ld["career_mode"]==0 and ld["career_tire_id"]=="child_bike" and near(ld["speed"],chosen) and near(math.degrees(ld["aim"]),heading,.01),"actual trace real child release identity")
    terminal=[x for x in trace if x["event"]=="run_complete"]
    need(len(terminal)<=1,"one actual terminal event maximum")
    rows=d["observations"];end=d["solver_steps"]
    need(1<=end<=9000 and len(rows)>=2 and rows[0]["step"]==0 and rows[-1]["step"]==end and d["state"]==rows[-1]["state"],"actual complete physical observation window")
    need([r["step"] for r in rows]==list(range(0,end+1,12))+([] if end%12==0 else [end]),"actual ordered fixed samples plus true terminal")
    need(rows[0]["position"]==d["start_position"] and near(rows[0]["speed_mps"],chosen,.001),"actual initial position/no injected velocity")
    if d["state"]=="RUNNING":need(end==9000 and not terminal,"full 75 solver seconds, no premature artificial stop")
    else:
        need(d["state"]=="RESULTS" and len(terminal)==1,"natural terminal result recorded")
        t=terminal[0]["data"]
        need(t["reason"] in ("OUT OF MAP","RUN COMPLETE"),"unstable or unexpected terminal reason")
        need(isinstance(t["final_motion"],dict) and t["final_motion"].get("outside_map") is (t["reason"]=="OUT OF MAP"),"actual terminal boundary/rest cause")
    need(not any(r["state"]!="RUNNING" for r in rows[:-1]),"no auto-retry or second run")
    ground_errors=[];qualified=[];terrain_counts={};distance=0.;teleport=[];wet_samples=0;wet_sites=set();geographic_sites=set()
    for i,r in enumerate(rows):
        need(near(r["solver_s"],r["step"]/120) and vec(r["position"]) and vec(r["velocity"]) and vec(r["angular"]) and vec(r["profile_normal"]),"finite genuine motion/terrain row")
        need(finite(r["game_s"],r["speed_mps"],r["horizontal_speed_mps"],r["profile_ground_y"],r["path_m"],r["cinematic_scale"]) and near(r["speed_mps"],math.hypot(*r["velocity"]),.002) and near(r["horizontal_speed_mps"],math.hypot(r["velocity"][0],r["velocity"][2]),.002),"actual raw velocity norm")
        need(type(r["supported_body"]) is bool and type(r["physical_ground_ray"]) is bool and type(r["actual_in_water"]) is bool,"actual separate support and wet witnesses")
        if i:
            prev=rows[i-1];dt=r["solver_s"]-prev["solver_s"]
            need(0<=r["game_s"]-prev["game_s"]<=dt+.025,"non-reversed physical/game clock")
            stepdist=math.dist(r["position"],prev["position"]);distance+=stepdist
            if stepdist>(max(r["speed_mps"],prev["speed_mps"])+25.)*dt+1:teleport.append({"step":r["step"],"distance_m":stepdist})
        terrain_counts[r["surface"]]=terrain_counts.get(r["surface"],0)+1
        if r["physical_ground_ray"]:
            n=r["physical_ground_normal"];need(vec(n) and n[1]>.01 and near(math.hypot(*n),1,.002) and finite(r["physical_ground_y"],r["physical_radius_clearance_m"]),"actual ground collider normal")
            need(near(r["physical_radius_clearance_m"],r["position"][1]-r["physical_ground_y"]-d["radius_m"],.002),"actual physical ray clearance readback")
            ground_errors.append(abs(r["physical_ground_y"]-r["profile_ground_y"]))
            if r["horizontal_speed_mps"]>.15:
                grade=-(n[0]*r["velocity"][0]+n[2]*r["velocity"][2])/(r["horizontal_speed_mps"]*n[1])
                need(near(r["physical_grade_along_travel"],grade,.0002),"actual signed grade from physical normal/current velocity")
                if r["supported_body"] and r["horizontal_speed_mps"]>=.5:qualified.append(r)
            else:need(r["physical_grade_along_travel"] is None,"no grade direction while stationary")
        else:need(all(r[k] is None for k in ("physical_ground_y","physical_ground_normal","physical_grade_along_travel","physical_radius_clearance_m")),"no manufactured collider ray")
        if r["water_cell"]>=0:
            geographic_sites.add(r["water_cell"]);need(finite(r["water_level"]),"actual geographic water level")
        else:need(r["water_level"] is None,"dry geographic water level is absent")
        if r["actual_in_water"]:
            wet_samples+=1;wet_sites.add(r["active_water_site"]);need(r["active_water_site"]>=0,"actual active wet site")
    need(not teleport,"unexpected sampled motion discontinuity "+str(teleport[:3]))
    hits=[q for q in trace if q["event"]=="career_hit"]
    ids=[q["data"]["target"] for q in hits]
    need(len(ids)==len(set(ids)) and set(ids)==set(d["ledger"]),"actual recorded unique hit ledger")
    for x in hits:need(x["data"]["evidence_ns"]>0 and x["data"]["speed_mps"]>=1.2,"actual hit evidence")
    water=[x for x in trace if x["event"]=="water_entry"];exits=[x for x in trace if x["event"]=="water_exit"]
    need(len(water)==rows[-1]["water_entries"] and len(exits)<=len(water),"actual water entry counts, not fabricated")
    for x in water:
        w=x["data"];need(vec(w["position"]) and finite(w["speed"],w["water_level"]) and w["pond"]>=0 and type(w["skip"]) is bool,"real water entry event fields")
    disturbances=[(x["physics_tick"]-begin)/120 for x in trace if x["event"] in DISTURBANCE]
    eps=episodes(rows,disturbances)
    kinds=[x["kind"] for x in eps];transitions=sum(a!=b for a,b in zip(kinds,kinds[1:]))
    clean=[x for x in eps if x["undisturbed_nearby_trace"]]
    supported_up=[x for x in eps if x["kind"]=="uphill"]
    supported_down=[x for x in eps if x["kind"]=="downhill"]
    clean_response=[x for x in clean if x["expected_signed_speed_response"]]
    measured_roller=bool(supported_up and supported_down and transitions>=2)
    return {"arm":arm,"power":power,"heading":heading,"actual_power_mps":chosen,"duration_solver_s":rows[-1]["solver_s"],"duration_game_s":rows[-1]["game_s"],"runner_wall_s":d["runner_wall_s"],"state":d["state"],"stop_reason":terminal[0]["data"]["reason"] if terminal else None,"endpoint":rows[-1]["position"],"path_sample_chord_m":distance,"actual_path_m":rows[-1]["path_m"],"max_x_m":max(r["position"][0] for r in rows),"min_x_m":min(r["position"][0] for r in rows),"beyond_new_meadow_x34_samples":sum(r["position"][0]>34 for r in rows),"terrain_sample_counts":terrain_counts,"actual_supported_grade_samples":len(qualified),"actual_ground_ray_samples":len(ground_errors),"ground_height_error_p95_m":pct(ground_errors,.95),"actual_grade_min":min((r["physical_grade_along_travel"] for r in qualified),default=None),"actual_grade_max":max((r["physical_grade_along_travel"] for r in qualified),default=None),"actual_supported_grade_episodes":eps,"actual_grade_transitions":transitions,"actual_roller_coaster_observed":measured_roller,"undisturbed_expected_uphill_slowdown_count":sum(x["kind"]=="uphill" for x in clean_response),"undisturbed_expected_downhill_speedup_count":sum(x["kind"]=="downhill" for x in clean_response),"actual_speed_span_mps":max(r["horizontal_speed_mps"] for r in rows)-min(r["horizontal_speed_mps"] for r in rows),"unique_hit_ids":ids,"direct_solver_manifold_hit_ids":[x["data"]["target"] for x in hits if x["data"]["evidence_type"]=="solver_manifold"],"score":d["score"],"actual_water_entry_events":[x["data"] for x in water],"actual_water_exit_count":len(exits),"actual_wet_samples":wet_samples,"actual_sampled_wet_sites":sorted(wet_sites),"geographic_water_cells_only":sorted(geographic_sites),"save_after":d["save_after"]}
def main():
    p=argparse.ArgumentParser()
    p.add_argument("root",type=pathlib.Path);p.add_argument("--arms",nargs="+",choices=("positive","stock","negative"),default=["positive"]);p.add_argument("--powers",nargs="+",choices=("default","high"),default=["default"]);p.add_argument("--require-roller-coaster",action="store_true");p.add_argument("--output",type=pathlib.Path)
    a=p.parse_args();rows=[];errors=[]
    for arm in a.arms:
        for power in a.powers:
            for heading in HEADINGS:
                try:rows.append(arm_read(a.root/arm/power/f"h{heading}",arm,power,heading))
                except Exception as e:errors.append(f"{arm}/{power}/{heading}: {e}")
    coverage={}
    for arm in a.arms:
        for power in a.powers:
            routes=[x for x in rows if x["arm"]==arm and x["power"]==power]
            spread=max((math.dist((x["endpoint"][0],x["endpoint"][2]),(y["endpoint"][0],y["endpoint"][2])) for x in routes for y in routes),default=0.)
            coverage[f"{arm}/{power}"]={"actual_routes":len(routes),"furthest_x_m":max((x["max_x_m"] for x in routes),default=None),"endpoint_spread_m":spread,"routes_with_actual_roller_coaster":sum(x["actual_roller_coaster_observed"] for x in routes),"routes_with_clean_uphill_slowdown":sum(x["undisturbed_expected_uphill_slowdown_count"]>0 for x in routes),"routes_with_clean_downhill_speedup":sum(x["undisturbed_expected_downhill_speedup_count"]>0 for x in routes),"actual_water_entry_count":sum(len(x["actual_water_entry_events"]) for x in routes)}
    comparisons={}
    for power in a.powers:
        for h in HEADINGS:
            pair={x["arm"]:x for x in rows if x["power"]==power and x["heading"]==h}
            if "positive" in pair and "stock" in pair:
                x,y=pair["positive"],pair["stock"]
                comparisons[f"{power}/{h}"]={"endpoint_separation_m":math.dist((x["endpoint"][0],x["endpoint"][2]),(y["endpoint"][0],y["endpoint"][2])),"grade_transition_delta":x["actual_grade_transitions"]-y["actual_grade_transitions"],"actual_path_delta_m":x["actual_path_m"]-y["actual_path_m"],"actual_water_entry_delta":len(x["actual_water_entry_events"])-len(y["actual_water_entry_events"])}
            if "stock" in pair and "negative" in pair:
                s,n=pair["stock"],pair["negative"]
                # Compare read-only exact physical samples and source receipt;
                # runner elapsed time is not a deterministic physics field.
                try:
                    raw=[]
                    for arm in ("stock","negative"):
                        log=(a.root/arm/power/f"h{h}"/"run.log").read_text()
                        d=[decode(x.split("IRISH_EXTENDED_ROUTE ",1)[1]) for x in log.splitlines() if x.startswith("IRISH_EXTENDED_ROUTE ")][0]
                        raw.append({k:d[k] for k in ("observations","ledger","score","state","start_position","save_before","save_after","radius_m","mass_kg")})
                    need(raw[0]==raw[1],"stock/negative actual motion, grade, water, score and save parity")
                    comparisons.setdefault(f"{power}/{h}",{})["stock_negative_exact_physical_parity"]=True
                except Exception as e:errors.append(f"stock/negative/{power}/{h}: {e}")
    positive=[x for x in rows if x["arm"]=="positive"]
    roller=any(x["actual_roller_coaster_observed"] and x["undisturbed_expected_uphill_slowdown_count"]>0 and x["undisturbed_expected_downhill_speedup_count"]>0 for x in positive)
    result={"actual_mechanics_valid":not errors and len(rows)==len(a.arms)*len(a.powers)*len(HEADINGS),"actual_roller_coaster_with_clean_speed_response_observed":roller,"whole_map_visual_qualification":False,"physical_user_gpu_qualification":False,"water_required":False,"scope":"Natural actual route observations only; static world geography and screenshot qualification are separate. Signed speed correlation is not exclusive gravity attribution.","coverage":coverage,"same_heading_course_comparisons":comparisons,"routes":rows,"errors":errors}
    payload=json.dumps(result,indent=2,allow_nan=False);print(payload)
    if a.output:a.output.write_text(payload+"\n")
    return 0 if result["actual_mechanics_valid"] and (not a.require_roller_coaster or roller) else 1
if __name__=="__main__":sys.exit(main())
