#!/usr/bin/env python3
"""Independent actual source, event, physical, native decoded-frame gates.
No source/renderer/physics process is started by this verifier.
"""
import argparse,hashlib,json,math,pathlib
from PIL import Image
SOURCE="440c9b90f74aeed8bd1e540b7c3cb5632999c4ed"
TREE="c29caf6c41eddaafee537fb3eb3ff2480bffb953"
TAG="v0.4.6-preview"
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def load(p):return json.loads(p.read_text())
def req(ok,label):
    if not ok:raise RuntimeError(label)
def norm(v):return math.sqrt(sum(x*x for x in v))
def trace_path(d,q):
    p=d/q["trace"]["path"];req(p==d/"runtime.jsonl" and sha(p)==q["trace"]["sha256"],"actual raw trace digest")
    return [json.loads(x) for x in p.read_text().splitlines()]
def basic(d,q,kind,route):
    req(q["source_commit"]==SOURCE and q["release_tag"]==TAG and q["availability"]=="released" and q["public_release_tag_verified"] and not q["public_media_eligible"] and not q["editorial_accepted"],"current released provenance, no editorial self-claim")
    receipt=q["release_receipt"];rp=d.parent/"public-release-receipt.json";req(rp.is_file() and sha(rp)==q["release_receipt_sha256"] and load(rp)==receipt,"external pre-capture release receipt bytes");req(receipt["source_commit"]==SOURCE and receipt["source_tree"]==TREE and receipt["tag_commit"]==SOURCE and receipt["release_id"]==502908856 and receipt["draft"] is False and receipt["production_paths_exact"] is True,"exact official receipt")
    req(not q["diagnostics"]["errors"],"actual source route no errors")
    rows=q["frames"];n=120 if kind=="creator" else 150
    req(len(rows)==n and all(row["index"]==i for i,row in enumerate(rows)),"all actual contiguous rows")
    req(all(rows[i+1]["physics_tick"]-rows[i]["physics_tick"]==4 and rows[i+1]["process_frame"]-rows[i]["process_frame"]==1 for i in range(n-1)),"actual 120Hz physics/30Hz process cadence")
    t=trace_path(d,q);req(t[0]["event"]=="session_start" and t[0]["data"]["physics_hz"]==120,"real source LabTrace")
    lo,hi=rows[0]["physics_tick"],rows[-1]["physics_tick"]
    e=q["event"];req(e["name"] not in {"sample","session_start","session_end","ready","launch"},"actual non-setup source event")
    w=next((x for x in t if x["event"]==e["name"] and x["seq"]==e["seq"] and x["physics_tick"]==e["physics_tick"]),None)
    req(w and lo<=w["physics_tick"]<=hi and isinstance(w["data"],dict) and w["data"],"actual event in window")
    if route:
        req(t[0]["data"]["display_driver"]=="headless" and q["technical_gate_passed"] is False,"headless not native")
    else:
        req(q["renderer"]=="forward_plus" and q["driver"]=="vulkan" and t[0]["data"]["display_driver"]!="headless","actual native renderer and trace")
        c=q["diagnostics"]["actual_capture_clock"]
        req(c["actual_physics_ticks"]==4*n and abs(c["actual_unscaled_total"]-n/30)<.002 and len(c["frame_rows"])==n and all(x["accepted"] for x in c["frame_rows"]),"actual postdraw clock")
        seen=set()
        for i,x in enumerate(rows):
            p=d/f"frame_{i:04d}.png";h=sha(p)
            req(x["path"]==p.name and x["sha256"]==h and h not in seen and x["draw_calls"]>0 and x["primitives"]>0,"native raw frame, actual draws and distinct digest")
            seen.add(h)
            with Image.open(p) as im: req(im.format=="PNG" and im.size==(1280,720),"actual 720p PNG");im.verify()
            with Image.open(p) as im:im.load()
    return rows,t,w
def everest(q,r,t,w):
    req(not q["staged"] and q["tire"]=="ultra_mining_truck" and q["actual_source_launch"]["no_tire_pose_write"] and q["actual_source_launch"]["no_camera_pose_write"] and q["actual_source_launch"]["no_target_write"],"actual legal giant release, no staging")
    req(w["event"] in ["physical_target_hit","snow_avalanche_release"],"actual source hit/slab; passive sample not eligible")
    o=[x["observation"] for x in r];view=o[0]["manual_view"];name="DESCENT" if view==2 else "SKATE CAM"
    req(view in [2,3] and all(x["source_camera"]==name and x["manual_view"]==view and not x["formation_active"] and x["camera_ground_clearance_m"]>.3 for x in o),"actual selected public C2/C3")
    req(all(x["time_scale"]==1 and all(math.isfinite(v) for row in x["camera_pose"] for v in row) for x in r),"normal unaltered time and camera")
    req(sum(x["full"] and x["line_clear"] for x in o)>=113 and sum(.09<=x["height_ratio"]<=.8 for x in o)>=90 and sum(x["camera_side_dot"]<=.65 for x in o)>=45,"exact original whole/close/side gates")
    req(o[0]["position"][1]-min(x["position"][1] for x in o)>40 and sum(x["tire_clearance_m"]>5 and x["velocity"][1]<-5 for x in o)>=34 and max(x["speed_mps"] for x in o)>=27.78 and o[-1]["path_m"]-o[0]["path_m"]>100,"real cliff fall and path")
    req(sum(any(h["distance_m"]<=100 and h["source_collider"] for h in x["terrain_sensor"]) for x in o)>=30 and sum(any(h["distance_m"]<=100 and h["fixed_source_sun_dot"]>=.35 for h in x["terrain_sensor"]) for x in o)>=20,"actual foreground and lit terrain normal")
    contacts=[c for c in q["actual_solver_terrain_contact_ticks"] if r[0]["physics_tick"]<=c["physics_tick"]<=r[-1]["physics_tick"] and any(m["impulse_ns"]>0 and m["actual_terrain"] for m in c["actual_manifolds"])]
    req(contacts and any(x["tire_clearance_m"]>5 and x["velocity"][1]<-5 and r[i]["physics_tick"]<contacts[0]["physics_tick"] for i,x in enumerate(o)),"actual ground manifold after real fall")
    return {"actual_surface_contact":contacts[0],"actual_source_event":w,"metrics":q["metrics"]}
def creator(q,r,t,w):
    req(not q["staged"] and q["actual_source_launch"]["no_tire_pose_write"] and q["actual_source_launch"]["no_camera_pose_write"] and q["actual_source_launch"]["no_target_write_after_launch"] and len(q["actual_source_launch"]["layout"])==6,"actual original public layout and legal release")
    recipes={"chain-v1":[(0,2,0),(0,6,.1),(1,10,-.1),(0,14,0),(3,19,0),(0,26,0)],"staggered-v2":[(0,2,.3),(0,3.6,-.7),(1,5.5,-1.2),(0,9,-1.5),(3,19,-2.6),(0,26,-3.1)]}
    actual=q["actual_source_launch"];recipe=actual.get("layout_recipe","chain-v1")
    req(recipe in recipes and q["release_receipt"]["configuration"].get("recipe","chain-v1")==recipe,"actual predeclared recipe receipt")
    launch=next(e for e in t if e["event"]=="sandbox_launch")
    placement=[e["data"] for e in t if e["event"]=="placement" and e["seq"]<launch["seq"]]
    def match(rows):return len(rows)==6 and all(row["kind"]==kind and math.isclose(row["x"],x,abs_tol=1e-6) and math.isclose(row["z"],z,abs_tol=1e-6) for row,(kind,x,z) in zip(rows,recipes[recipe]))
    req(match(actual["layout"]) and match(placement),"actual original public placement trace matches exact legal recipe before launch")
    o=[x["observation"] for x in r];view=o[0]["source_camera_choice"];lo,hi=r[0]["physics_tick"],r[-1]["physics_tick"]
    contacts={e["data"]["prop"]:e["physics_tick"] for e in t if e["event"]=="sandbox_contact" and lo<=e["physics_tick"]<=hi and any(c["prop"]==e["data"]["prop"] and abs(c["physics_tick"]-e["physics_tick"])<=1 for c in q["actual_direct_body_entered"])}
    req(w["event"]=="sandbox_contact" and w["data"]["prop"] in contacts and len(contacts)>=2 and lo+24<=w["physics_tick"]<=lo+180,"two actual source contacts/independent body callback in window")
    tire=lambda x:x["tire_whole"] and x["tire_terrain_clear"] and x["camera_ground_clearance"]>.3
    visible=lambda b:not b["frozen"] and b["bounds"]["whole"] and b["bounds"]["terrain_clear"] and b["bounds"]["height_ratio"]>=.025
    moving=lambda b,tick:b["id"] in contacts and tick>=contacts[b["id"]] and visible(b) and b["speed_mps"]>.5 and b["displacement_m"]>.10
    pre=sum(tire(x) and sum(visible(b) for b in x["props"])>=2 for row,x in zip(r,o) if row["physics_tick"]<w["physics_tick"])
    both=sum(tire(x) and sum(moving(b,row["physics_tick"]) for b in x["props"])>=2 for row,x in zip(r,o) if row["physics_tick"]>=w["physics_tick"])
    ids={b["id"] for row,x in zip(r,o) for b in x["props"] if moving(b,row["physics_tick"])}
    post=sum(tire(x) and x["tire_speed_mps"]>2 for row,x in zip(r,o) if row["physics_tick"]>w["physics_tick"])
    req(pre>=6 and both>=8 and len(ids)>=2 and post>=15 and math.dist(o[0]["tire_pose"][0],o[-1]["tire_pose"][0])>10,"readable real precontact/chain movement and followthrough")
    req(sum(tire(x) for x in o)>=91 and sum(tire(x) and .09<=x["tire_height_ratio"]<=.8 for x in o)>=72 and all(x["running"] and x["source_camera_choice"]==view and (x["actual_skate_active"] if view==0 else x["actual_formation_active"] if view==1 else not x["actual_formation_active"]) for x in o) and all(x["time_scale"]==1 for x in r),"actual whole/close and continuous original public camera")
    return {"actual_source_event":w,"actual_contact_ids":sorted(contacts),"actual_pre_pair_frames":pre,"actual_two_moving_prop_frames":both,"actual_visible_moving_ids":sorted(ids)}
def irish(q,r,t,w):
    i=q["initial"];target=q["target"];tid=target["id"];setup=q["actual_setup"]
    req(q["staged"] and i["no_target_write"] and i["no_camera_pose_write"] and abs(i["staged_speed_kmh"]-100)<.001 and not setup["actual_mapped_source"] and not setup["actual_explicit_mapped_flag"] and target["actual_source_mesh"]=="res://assets/models/dairy-cow.glb" and target["physical_mass_kg"]>100 and target["actual_skeleton_bones"]>5,"authored stock initial tire-only actual named source")
    m=next(x for x in t if x["event"]=="wildlife_momentum" and x["data"]["target"]==tid);v=m["data"]
    req(v["contact_evidence"]=="solver_manifold" and v["solver_impulse_ns"]>0 and v["momentum_error"]<.02 and v["ragdoll_momentum_error"]<.03 and v["energy_after_j"]<=v["energy_before_j"]+.1,"actual solver and finite momentum/energy")
    req(norm(v["tire_before"])*3.6>=90 and norm(v["impulse"])>100 and norm(v["animal_after"])>.5 and any(x["target"]==tid and x["source"]=="RigidBody3D.body_entered" and abs(x["physics_tick"]-m["physics_tick"])<=1 for x in q["actual_direct_body_entered"]),"actual high-speed named contact")
    react=next(x for x in t if x["event"]=="wildlife_reaction" and x["data"]["target"]==tid)
    req(w["event"]=="wildlife_orbit_enter" and w["data"]["target"]==tid and w["data"]["duration_real_s"]==4 and w["data"]["factor"]==.3 and react["data"]["reaction"]=="articulated_ragdoll" and react["data"]["physical_bodies"]>5 and react["data"]["constraints"]>4,"original real four-second orbit/ragdoll")
    req(all(x["manual"]==0 for x in r) and r[0]["physics_tick"]<=m["physics_tick"]<=r[-1]["physics_tick"],"actual automatic camera and event window")
    near=min(range(len(r)),key=lambda j:abs(r[j]["physics_tick"]-m["physics_tick"]));before=r[:near];after=r[near:];orbit=[x for x in r if x["actual_orbit_active"]]
    req(110<=len(orbit)<=125 and max(x["actual_orbit_elapsed"] for x in r)==4 and all(abs(x["actual_time_scale"]-.3)<.001 for x in orbit),"actual source slow clock")
    visible=lambda x:x["animal_whole"] and x["animal_static_line_clear"] and .10<=x["animal_height_ratio"]<=.85 and x["camera_ground_clearance"]>.3
    lens=lambda x:x["actual_lens"]["profile"]=="WILDLIFE_ORBIT_DETAIL" and 49<=x["actual_lens"]["focal_mm"]<=80 and x["actual_lens"]["aperture_f"]<3.3 and abs(x["actual_lens"]["focus_m"]-x["actual_lens"]["target_focus_m"])/max(.25,x["actual_lens"]["target_focus_m"])<.28
    pre=sum(visible(x) and x["tire_whole"] for x in before);animal=sum(visible(x) for x in orbit);tele=sum(visible(x) and lens(x) for x in orbit)
    paired=[x for x in orbit if math.dist(x["animal_center"],x["tire_pose"][0])<4];pair=sum(visible(x) and x["tire_whole"] for x in paired)
    displacement=max(math.dist(x["animal_center"],r[near]["animal_center"]) for x in orbit);move=max(math.dist(x["camera_pose"][0],r[near]["camera_pose"][0]) for x in orbit)
    recovery=sum(not x["actual_orbit_active"] and abs(x["actual_time_scale"]-1)<.001 and x["tire_whole"] for x in after)
    req(pre>=3 and animal>=90 and tele>=80 and (not paired or pair>=max(3,len(paired)*.85)) and displacement>=.4 and move>=1.5 and recovery>=8 and tid in r[-1]["hit_ids"] and r[-1]["path_m"]>r[near]["path_m"],"original strict actual animal/tire/telephoto/recovery geometry")
    return {"actual_source_event":w,"actual_momentum_event":m,"actual_ragdoll":react,"actual_pre_pair_frames":pre,"actual_orbit_frames":len(orbit),"actual_whole_animal_frames":animal,"actual_telephoto_frames":tele,"actual_displacement_m":displacement,"actual_camera_move_m":move,"actual_recovery_frames":recovery}
def physical_rows(kind,rows):
    # Independent deterministic replay guard: only physics state, not the
    # actual renderer camera process pose or absolute runner frame IDs.
    if kind=="creator": return [[o["tire_pose"],o["tire_velocity"],o["tire_spin"],o["actual_contacts"],[[b[k] for k in ("id","pose","velocity","displacement_m","frozen")] for b in o["props"]]] for o in (x["observation"] for x in rows)]
    if kind=="everest":return [[o[k] for k in ("position","velocity","spin","path_m","score","hits")] for o in (x["observation"] for x in rows)]
    return [[x[k] for k in ("tire_pose","tire_velocity","tire_spin","animal_center","actual_bones","score","hit_ids","path_m","actual_time_scale")] for x in rows]
def verify(d,kind,route=False,prior=None):
    raw=d/("scout.json" if kind=="irish" and route else "capture-unverified.json" if kind=="irish" else "route-proof.json" if route else "capture.json")
    q=load(raw);r,t,w=basic(d,q,kind,route);details={"everest":everest,"creator":creator,"irish":irish}[kind](q,r,t,w)
    if not route:
        req(prior is not None,"native requires separately green exact prior headless route")
        p,_,pr,_,pw,_=verify(prior,kind,True)
        req(p["initial_pose"]==q["initial_pose"] and p["initial_velocity"]==q["initial_velocity"] and p["initial_spin"]==q["initial_spin"] and p["camera_type"]==q["camera_type"],"exact same source initial physical release and camera")
        if kind=="creator":req(p["actual_source_launch"].get("layout_recipe","chain-v1")==q["actual_source_launch"].get("layout_recipe","chain-v1"),"same predeclared Creator recipe")
        req(physical_rows(kind,pr)==physical_rows(kind,r),"actual headless/native same physical route")
        req(pw["event"]==w["event"] and pw["data"]==w["data"] and pw["physics_tick"]-pr[0]["physics_tick"]==w["physics_tick"]-r[0]["physics_tick"],"actual source event same relative window")
        if kind=="everest":req(q["actual_sun"]["lux"]>0 and q["actual_sun"]["fixed_source_direction_alignment"]>.99,"released actual source sun")
        if kind=="irish":req(q["capture_process_completed"] and (d/"capture.json").exists() is False,"raw Irish capture never self-approved")
        else:req(q["technical_gate_passed"] is True,"source native process qualified")
    return q,raw,r,t,w,details
def main():
    p=argparse.ArgumentParser();p.add_argument("take",type=pathlib.Path);p.add_argument("--kind",required=True,choices=["everest","creator","irish"]);p.add_argument("--route-only",action="store_true");p.add_argument("--headless-proof",type=pathlib.Path);a=p.parse_args()
    q,raw,r,t,w,details=verify(a.take,a.kind,a.route_only,a.headless_proof)
    result={"technical_pass":True,"native_rendered":not a.route_only,"editorial_accepted":False,"source_commit":SOURCE,"source_release_tag":TAG,"kind":a.kind,"raw_capture_sha256":sha(raw),"details":details}
    (a.take/"independent-verification.json").write_text(json.dumps(result,indent=2)+"\n")
    if a.kind=="irish" and not a.route_only:
        # Keep raw source manifest unchanged; independent accepted technical
        # derivative only after strict source/physics/native checks. No editorial.
        q["technical_gate_passed"]=True;q["independent_raw_capture_sha256"]=sha(raw);q["independent_verification_sha256"]=sha(a.take/"independent-verification.json");(a.take/"capture.json").write_text(json.dumps(q,indent=2)+"\n")
    print(json.dumps(result,indent=2))
if __name__=="__main__":main()
