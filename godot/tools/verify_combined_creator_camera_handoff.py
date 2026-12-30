#!/usr/bin/env python3
"""Compare actual Creator public route across candidate flag arms, no visual claim."""
import argparse,json,math,pathlib,sys
p=argparse.ArgumentParser();p.add_argument("root",type=pathlib.Path);a=p.parse_args()
def unique(rows):
    out={}
    for k,v in rows:
        if k in out:raise ValueError("duplicate key "+k)
        out[k]=v
    return out
def load(s):return json.loads(s,object_pairs_hook=unique,parse_constant=lambda k:(_ for _ in ()).throw(ValueError(k)))
errors=[];reports={};raw={}
def need(ok,label):
    if not ok:raise ValueError(label)
def physical(d):
    # Absolute engine tick/instance IDs differ with legal camera navigation,
    # compare all actual body and prop state rows after identical launch.
    return [[f["body_pose"],f["body_velocity"],f["body_spin"],f["body_speed"],f["hits"],[(p["id"],p["actual"]) for p in f["props"]]] for f in d["frames"]]
def max_delta(a,b):
    if isinstance(a,bool) or isinstance(b,bool) or a is None or b is None or isinstance(a,str) or isinstance(b,str):
        need(a==b,"physical categorical difference");return 0.
    if isinstance(a,(int,float)) and isinstance(b,(int,float)):return abs(a-b)
    if isinstance(a,(list,tuple)) and isinstance(b,(list,tuple)):
        need(len(a)==len(b),"physical row count differs");return max((max_delta(x,y) for x,y in zip(a,b)),default=0.)
    if isinstance(a,dict) and isinstance(b,dict):
        need(a.keys()==b.keys(),"physical keys differ");return max((max_delta(a[k],b[k]) for k in a),default=0.)
    raise ValueError("physical incompatible type")
for view in range(3):
    for arm in ("stock","positive","negative"):
        key=f"{arm}-{view}"
        try:
            path=a.root/key/"raw"
            d=load((path/"route-scout.json").read_text())
            trace=[load(s) for s in (path/"runtime.jsonl").read_text().splitlines() if s.strip()]
            need(d["source_commit"]=="acadf195ac1f6126d4f0eb135892d5b1d264a0f9" and d["release_tag"]=="held-p1-acadf" and d["recipe"]=="control-v2" and d["camera_choice"]==view and d["expected_camera_review"]==(arm=="positive") and d["headless_route_only"] and not d["native_raster_proven"] and not d["editorial_accepted"] and not d["errors"],"actual exact route and startup identity")
            f=d["frames"];launch=d["launch"];life=d["camera_lifecycle"];expected=arm=="positive" and view!=0
            need(len(f)==240 and launch["no_body_or_camera_write"] and launch["recordless"] and launch["power"]==10 and launch["heading"]==0 and launch["actual_launches"]==1,"same legal original 240-frame route")
            need(life["at_launch"]["seeded"]==expected and life["at_launch"]["mount_count"]==int(expected) and life["at_editor"]["mount_count"]==int(expected) and not life["at_editor"]["seeded"] and not life["at_editor"]["chase_tracking"] and life["manual_cycle"]==[(view+i)%3 for i in (1,2,3)],"actual one source launch handoff and original manual/Stop")
            need(all(x["actual_camera_acquisition"]["mount_count"]==int(expected) and x["camera_choice"]==view and x["running"] and abs(x["time_scale"]-1)<1e-6 for x in f),"actual unchanged camera mode/time and no hit remount")
            need(all(f[i]["tick"]-f[i-1]["tick"]==4 and f[i]["process_frame"]-f[i-1]["process_frame"]==1 for i in range(1,len(f))),"actual source four physical ticks/process")
            ev=[]
            for e in trace:
                if e["event"]=="sandbox_contact":ev.append((e["data"]["prop"],e["data"]["speed"],e["data"]["position"]))
            need(len(ev)>=2 and len({x[0] for x in ev})>=2,"actual original source two contacts")
            first=min(c["tick"] for c in d["direct_contacts"])
            pre=[x for x in f if x["tick"]<first]
            close=[x for x in pre if x["body_full"] and x["body_clear"] and x["clearance"]>.3 and .09<=x["body_height_ratio"]<=.8]
            pair=[x for x in close if sum(not b["actual"]["frozen"] and b["projection"]["whole"] and b["projection"]["terrain_clear"] and b["projection"]["height_ratio"]>=.025 for b in x["props"])>=2]
            distance0=math.dist(f[0]["camera_pose"][0],f[0]["body_pose"][0])
            selected={"actual_seed":life["at_launch"],"first_camera_distance_m":distance0,"precontact_rows":len(pre),"precontact_whole_close_rows":len(close),"precontact_visible_pair_rows":len(pair),"actual_contact_events":ev}
            if expected:
                need(0<life["at_launch"]["seed_distance_m"]<=12.0 and distance0<=12.0,"actual safe noneditor initial eye")
                need(len(close)>=6 and len(pair)>=6,"actual readable approach on same original contact route")
                need(all(x["clearance"]>.3 for x in f),"actual terrain-safe follow")
            elif view!=0:
                need(distance0>25.,"actual unchanged stock editor handoff")
            raw[key]=(d,ev);reports[key]=selected
        except Exception as e:errors.append(key+": "+str(e))
for view in range(3):
    try:
        stock,stockev=raw[f"stock-{view}"]
        for arm in ("positive","negative"):
            d,ev=raw[f"{arm}-{view}"]
            delta=max_delta(physical(stock),physical(d))
            event_delta=max_delta(stockev,ev)
            need(delta<1e-5 and event_delta<1e-5,"actual physical trajectory or score contact altered")
            reports[f"{arm}-{view}"]["physical_max_delta"]=delta
            reports[f"{arm}-{view}"]["solver_contact_max_delta"]=event_delta
            if arm=="negative" or view==0:
                need(max_delta([f["camera_pose"] for f in stock["frames"]],[f["camera_pose"] for f in d["frames"]])<1e-5,"stock/negative or Skate actual camera changed")
    except Exception as e:errors.append(f"view {view} parity: "+str(e))
report={"acceptance":not errors and len(reports)==9,"actual_headless_only":True,"native_raster_proven":False,"editorial_accepted":False,"arms":reports,"errors":errors}
(a.root/"camera-handoff-verification.json").write_text(json.dumps(report,indent=2,allow_nan=False)+"\n")
print(json.dumps(report,indent=2));sys.exit(not report["acceptance"])
