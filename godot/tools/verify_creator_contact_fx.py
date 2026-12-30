#!/usr/bin/env python3
"""Independent actual Creator route scout; not native footage acceptance."""
import argparse,json,math,pathlib,statistics,sys
p=argparse.ArgumentParser()
p.add_argument("raw",type=pathlib.Path)
p.add_argument("--expected-fx",choices=("on","off"),required=True)
a=p.parse_args()
def unique(rows):
    out={}
    for k,v in rows:
        if k in out:raise ValueError("duplicate key "+k)
        out[k]=v
    return out
def load(s):return json.loads(s,object_pairs_hook=unique,parse_constant=lambda k:(_ for _ in ()).throw(ValueError(k)))
errors=[];report={"technical_route_qualified":False,"native_raster_proven":False,"editorial_accepted":False}
def need(ok,label):
    if not ok:errors.append(label)
try:
    d=load((a.raw/"route-scout.json").read_text())
    t=[load(s) for s in (a.raw/"runtime.jsonl").read_text().splitlines() if s.strip()]
    fs=d["frames"];contacts=d["direct_contacts"];recipe=d["recipe"];view=d["camera_choice"]
    need(d["source_commit"]=="440c9b90f74aeed8bd1e540b7c3cb5632999c4ed" and d["release_tag"]=="v0.4.6-preview" and d["candidate_commit"]=="ec8c697cc825eb5e40aadc8ea9bfcb1b02340274" and d["candidate_only"] is True and d["headless_route_only"] and not d["native_raster_proven"] and not d["public_media_eligible"],"strict current source headless-only")
    need(recipe=="steep-landing-v5" and view in (0,1,2) and not d["errors"],"actual known fixture and no failed runtime checks")
    expected_fx=a.expected_fx=="on"
    need(d["fx_expected"] is expected_fx and d["fx_effective"] is expected_fx and d["actual_witness_body"] is expected_fx and not d["actual_fx_root_present"] and not d["actual_fx_unresolved"],"actual profile, read-only witness body and no headless native spawn")
    plans=d["actual_fx_records"]
    events=[r for r in t if r["event"]=="creator_contact_fx"]
    misses=[r for r in t if r["event"]=="creator_contact_fx_unresolved"]
    need(not misses and len(plans)==len(events)==(3 if expected_fx else 0),"actual exactly three genuine material contact plans in positive and none in off")
    if expected_fx:
        names={x["prop"] for x in plans}
        need(names=={"Prop_000","Prop_001","Prop_002"},"actual same three direct dynamic source materials, no ramp FX or unaccepted props")
        for plan in plans:
            hits=[r for r in t if r["event"]=="sandbox_contact" and r["data"]["prop"]==plan["prop"]]
            traced=[r for r in events if r["data"]["prop"]==plan["prop"]]
            need(len(hits)==len(traced)==1 and traced[0]["data"]==plan and abs(hits[0]["physics_tick"]-plan["accepted_frame"])<=1 and abs(plan["witness_frame"]-plan["accepted_frame"])<=2,"actual original accepted source event and matching genuine solver tick")
            impulse=plan["actual_solver_impulse"];normal=plan["actual_solver_normal"];incoming=plan["actual_incoming"]
            j=abs(sum(x*y for x,y in zip(impulse,normal)));speed=math.sqrt(sum(x*x for x in incoming))
            need(plan["source_manifold"]=="PhysicsDirectBodyState3D.get_contact_impulse" and all(math.isfinite(x) for x in [*impulse,*normal,*incoming,*plan["actual_point"]]) and j>.00001 and abs(j-plan["impulse_ns"])<1e-3 and abs(speed-plan["actual_source_speed_mps"])<1e-4 and abs(plan["energy_j"]-.5*j*speed)<1e-2,"actual positive Jolt normal impulse/velocity/visual proxy from read-only solver state")
            need(not plan["actual_native_spawn"] and "actual_bound_chip_mesh" not in plan and plan["chip_visual_presentation"]["texture_only"] and plan["energy_is_visual_proxy_not_transfer"],"actual headless textured plan only, no false visual spawn")
    l=d["launch"]
    need(l["recordless"] and l["no_body_or_camera_write"] and l["actual_launches"]==1 and l["heading"]==0 and l["tire"]=="suv" and l["drop"]==(22 if recipe!="control-v2" else 10),"actual original legal editor/launch")
    if recipe=="steep-landing-v5":
        expected=[(0,9.6,.3),(0,14.9,-.10),(1,16.9,.05),(3,18,-.3),(0,23,.4),(1,26,.6),(0,31,-.47)]
        actual=[(int(o["kind"]),float(o["x"]),float(o["z"])) for o in l["layout"]]
        need(len(actual)==len(expected) and all(a[0]==b[0] and abs(a[1]-b[1])<.001 and abs(a[2]-b[2])<.001 for a,b in zip(actual,expected)),"actual exact imported legal landing corridor recipe")
    launches=[r for r in t if r["event"]=="sandbox_launch"]
    need(len(launches)==1 and abs(launches[0]["data"]["power"]-l["power"])<1e-5,"actual one source launch trace")
    tr={}
    for c in contacts:
        matches=[r for r in t if r["event"]=="sandbox_contact" and r["data"]["prop"]==c["prop"] and abs(r["physics_tick"]-c["tick"])<=1]
        if len(matches)==1:tr[c["prop"]]=(c,matches[0])
    dyn={k:v for k,v in tr.items() if not d["initial_props"][k]["frozen"]}
    need(len(dyn)>=2,"two distinct actual dynamic direct contacts")
    need(len(fs)>=90 and all(f["index"]==i and f["running"] and f["camera_choice"]==view and abs(f["time_scale"]-1)<1e-6 for i,f in enumerate(fs)),"actual uninterrupted route observations")
    need(all(fs[i]["tick"]-fs[i-1]["tick"]==4 and fs[i]["process_frame"]-fs[i-1]["process_frame"]==1 for i in range(1,len(fs))),"actual 4 solver ticks per fixed 30fps process observation")
    first=min((v[0]["tick"] for v in dyn.values()),default=-1)
    peak=max((v[0]["actual_speed_mps"] for v in dyn.values()),default=0.)
    need(peak>=10.70,"actual peak contact speed >=10.70m/s, around prior v4 contact")
    speeds=sorted((float(v[0]["actual_speed_mps"]) for v in dyn.values()),reverse=True)
    need(len(speeds)>=2 and speeds[1]>=8.0,"actual second distinct dynamic contact >=8m/s")
    # Scout chooses only contiguous real observations. Future native capture
    # must start before this contact and independently reproduce actual gates.
    windows=[]
    for i in range(max(0,len(fs)-119)):
        segment=fs[i:i+120]
        lo,hi=segment[0]["tick"],segment[-1]["tick"]
        if not lo+24<=first<=hi-60:continue
        both=pre=whole=post=0;visible=set()
        for f in segment:
            tire=f["body_full"] and f["body_clear"] and f["clearance"]>.3 and .09<=f["body_height_ratio"]<=.80
            whole+=int(tire)
            live=[b for b in f["props"] if not b["actual"]["frozen"] and b["projection"]["whole"] and b["projection"]["terrain_clear"] and b["projection"]["height_ratio"]>=.025]
            moving=[b for b in live if b["id"] in dyn and f["tick"]>=dyn[b["id"]][0]["tick"] and b["speed"]>.5 and b["displacement"]>.10]
            if f["tick"]<first and tire and len(live)>=2:pre+=1
            if f["tick"]>=first and tire and len(moving)>=2:both+=1;visible.update(b["id"] for b in moving)
            if f["tick"]>first and tire and f["body_speed"]>2:post+=1
        windows.append({"start_index":i,"end_index":i+119,"pre_pair_frames":pre,"dual_moving_frames":both,"whole_close_frames":whole,"post_motion_frames":post,"visible_dynamic_ids":sorted(visible)})
    windows.sort(key=lambda w:(w["dual_moving_frames"],w["whole_close_frames"],w["pre_pair_frames"]),reverse=True)
    best=windows[0] if windows else {}
    need(bool(best) and best["pre_pair_frames"]>=6 and best["dual_moving_frames"]>=8 and best["whole_close_frames"]>=91 and best["post_motion_frames"]>=15 and len(best["visible_dynamic_ids"])>=2,"actual strong contact-pair and continued-motion camera window")
    report.update({"public_media_eligible":False,"expected_fx":expected_fx,"actual_source_fx_plans":plans,"candidate_commit":d["candidate_commit"],"recipe":recipe,"camera_choice":view,"actual_direct_dynamic_contacts":sorted(dyn),"peak_actual_contact_speed_mps":peak,"actual_dynamic_contact_speeds_mps":{k:v[0]["actual_speed_mps"] for k,v in dyn.items()},"actual_speed_based_tire_kinetic_energy_j":{k:0.5*float(l["mass"])*float(v[0]["actual_speed_mps"])**2 for k,v in dyn.items()},"best_candidate_window":best,"actual_ramp_contacts":[k for k in tr if d["initial_props"][k]["kind"]==3],"maximum_actual_airborne_clearance_m":max((f["body_height_above_ground"] for f in fs),default=0.)})
    # Ramp is a legal opportunity; never claim it occurred absent real witness.
except Exception as e:errors.append(str(e))
report["errors"]=errors
report["technical_route_qualified"]=not errors
(a.raw/"route-scout-verification.json").write_text(json.dumps(report,indent=2,allow_nan=False)+"\n")
print(json.dumps(report,indent=2))
sys.exit(bool(errors))
