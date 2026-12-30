#!/usr/bin/env python3
"""Compare exact actual creator V5 environment stock/positive/negative source routes."""
import argparse,json,pathlib,sys,math
p=argparse.ArgumentParser();p.add_argument("root",type=pathlib.Path);a=p.parse_args()
def unique(rows):
    out={}
    for k,v in rows:
        if k in out:raise ValueError("duplicate key "+k)
        out[k]=v
    return out
def load(p):return json.loads(p.read_text(),object_pairs_hook=unique,parse_constant=lambda k:(_ for _ in ()).throw(ValueError(k)))
errors=[];results={}
def need(v,n):
    if not v:raise ValueError(n)
def equal(a,b):
    if isinstance(a,(int,float)) and not isinstance(a,bool) and isinstance(b,(int,float)) and not isinstance(b,bool):
        return math.isfinite(a) and math.isfinite(b) and abs(a-b)<=1e-4
    if type(a)!=type(b):return False
    if isinstance(a,list):return len(a)==len(b) and all(equal(x,y) for x,y in zip(a,b))
    if isinstance(a,dict):return a.keys()==b.keys() and all(equal(a[k],b[k]) for k in a)
    return a==b
for view in range(3):
    previous=None
    for arm in ("stock","positive","negative"):
        try:
            raw=a.root/f"camera-{view}-{arm}"/"raw"
            proof=load(raw/"route-scout-verification.json");source=load(raw/"route-scout.json");art=source["actual_art"]
            need(proof["technical_route_qualified"] and not proof["native_raster_proven"] and not proof["editorial_accepted"] and source["camera_choice"]==view and proof["expected_art"]==(arm=="positive"),"actual independent V5 source and art setup gates")
            frame_physics=[{k:f[k] for k in ("body_pose","body_speed","body_velocity","body_spin","props","hits","running","time_scale","camera_pose","camera_fov")} for f in source["frames"]]
            # Ignore camera projection within prop telemetry (camera variation
            # is presentation only); actual prop geometry and physics remain.
            for i,f in enumerate(frame_physics):
                f["relative_tick"]=source["frames"][i]["tick"]-source["frames"][0]["tick"]
                f["relative_process"]=source["frames"][i]["process_frame"]-source["frames"][0]["process_frame"]
                f["props"]=[{k:b[k] for k in ("id","actual","displacement","speed")} for b in f["props"]]
            contacts=[{**{k:c[k] for k in ("prop","actual_speed_mps","actual_source")},"relative_tick":c["tick"]-source["frames"][0]["tick"]} for c in source["direct_contacts"]]
            comparable={"actual_geometry":{k:art[k] for k in ("original_geometry_sha","original_collider_sha","original_ground_face_count","original_collider_face_count","ramp_collider_size","ramp_collider_pose")},"actual_launch":source["launch"],"initial_props":source["initial_props"],"physics":frame_physics,"contacts":contacts}
            if previous is None:previous=comparable
            else:need(equal(comparable,previous),"actual V5 source hull, body, props, score and contact parity; no visual collision or solver drift")
            results[f"{view}/{arm}"]={"frame_observations":len(frame_physics),"contact_rows":len(contacts),"scenic_count":art["scenic_count"],"ground_sha":art["original_geometry_sha"],"collider_sha":art["original_collider_sha"]}
        except Exception as e:errors.append(f"{view}/{arm}: {e}")
result={"acceptance":not errors and len(results)==9,"actual_routes":results,"native_raster_proven":False,"public_media_eligible":False,"editorial_accepted":False,"errors":errors}
print(json.dumps(result,indent=2,allow_nan=False));sys.exit(not result["acceptance"])
