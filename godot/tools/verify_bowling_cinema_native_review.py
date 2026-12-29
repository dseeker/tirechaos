#!/usr/bin/env python3
"""Independent actual native Bowling still review gate, never editorial/public acceptance."""
import argparse,hashlib,json,math,pathlib,sys
from PIL import Image

RUNTIME="ed484457e1531aee27405ac164d1a3cc57544338"
BASE="a03888ca39db3a1d408dfcca55c02ece1f3dced8"
SHOTS=("ready","skate","formation","chase-approach","chase-pin-motion","chase-scatter","skate-after-hit","result")
EFFECTS={"sun_flare","chromatic_aberration","distortion","depth_of_field","film_noise","lens_dirt"}

def unique(pairs):
    out={}
    for k,v in pairs:
        if k in out:raise ValueError("duplicate key "+k)
        out[k]=v
    return out

def read(path):return json.loads(path.read_text(),object_pairs_hook=unique)
def must(ok,label):
    if not ok:raise ValueError(label)
def vec(v):return isinstance(v,list) and len(v)==3 and all(isinstance(n,(float,int)) and not isinstance(n,bool) and math.isfinite(n) for n in v)
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def cross(a,b):return [a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]
def pose(p):
    must(isinstance(p,list) and len(p)==4 and all(vec(v) for v in p),"actual full pose")
    x,y,z=p[1:]
    must(all(abs(dot(b,b)-1)<.01 for b in (x,y,z)) and max(abs(dot(x,y)),abs(dot(y,z)),abs(dot(x,z)))<.01 and dot(cross(x,y),z)>.99,"actual basis")

def arm(root,expected):
    must((root/"exit-code.txt").read_text().strip()=="0","actual native process clean exit")
    log=(root/"console.log").read_text()
    must(not any(e in log for e in ("SCRIPT ERROR:","Parse Error:","Failed to load script")),"actual runtime script errors")
    d=read(root/"bowling-native-review.json")
    must(d["review_only"] is True and d["editorial_accepted"] is False and d["promo_eligible"] is False and d["actual_app_wall_time_proven"] is False,"not marketing or real-time acceptance")
    must(d["runtime_review_source"]==RUNTIME and d["published_baseline"]==BASE and d["expected_optics"] is expected,"exact held runtime identity")
    must(d["renderer"]=="forward_plus" and d["driver"]=="vulkan" and d["adapter"] and d["engine"].startswith("4.8"),"actual native backend")
    must(d["native_technical_pass"] is True and d["failures"]==0 and d["checks"]>10,"native actual checks")
    settings=d["actual_settings"];must(settings["quality"]==2 and settings["film_look"] is True and settings["lens_strength"]==1. and settings["reduce_motion"] is False and settings["contact_shadows"] is False,"matching actual High indoor settings")
    must(d["frame_size"]==[1280,720],"actual viewport")
    rows=d["frames"];must(tuple(r["shot"] for r in rows)==SHOTS,"actual matched scene shots")
    hashes=set();seen=None;active=set();selective=0;film=0
    for i,r in enumerate(rows):
        must(r["index"]==i and r["path"]==f"{i:02}-{SHOTS[i]}.png","actual frame identity")
        p=root/r["path"]; digest=hashlib.sha256(p.read_bytes()).hexdigest()
        must(digest==r["sha256"] and digest not in hashes,"actual nonduplicate PNG hash")
        hashes.add(digest)
        with Image.open(p) as im:must(im.format=="PNG" and im.size==(1280,720),"actual PNG");im.verify()
        with Image.open(p) as im:im.load()
        must(r["draw_calls"]>0 and r["primitives"]>0 and 5<r["camera_fov"]<150 and abs(r["time_scale"]-1.)<1e-6,"actual draw/fov/ordinary time")
        if seen is not None:must(r["process_frame"]>seen["process_frame"] and r["physics_tick"]>=seen["physics_tick"] and r["drawn_usec"]>seen["drawn_usec"],"actual chronological drawn frames")
        seen=r
        if r["shot"] not in ("ready","result"):
            camera_label={"skate":"SKATE CAM","formation-drone":"FORMATION","manual-chase":"CHASE"}[r["camera_type"]]
            must(r["actual_hud_status"].endswith(camera_label),"actual drawn HUD camera label matches source camera")
        pose(r["actual_camera_pose"])
        if r["actual_tire"] is not None:pose(r["actual_tire"]);must(vec(r["actual_tire_velocity"]),"actual body velocity")
        must(len(r["actual_pins"])==10,"actual pin bodies")
        for pin in r["actual_pins"]:
            pose(pin["transform"])
            must(vec(pin["velocity"]) and vec(pin["angular_velocity"]) and pin["displacement_m"]>=0,"actual pin motion")
        o=r["lens_effects"];must(EFFECTS<=set(o),"actual optics observer")
        for k in EFFECTS:
            e=o[k];must(isinstance(e["active"],bool) and isinstance(e["implemented"],bool) and e["source"] and (not e["active"] or e["implemented"]),"actual source optic fields")
        must(not o["sun_flare"]["active"] and not o["lens_dirt"]["active"],"indoor is not source sunlight")
        initialized=o.get("actual_uniform_initialized",{})
        for k,required in {"film_noise":("film_grade_strength","reduced_backend"),"distortion":("distortion",),"chromatic_aberration":("strength",)}.items():
            if o[k]["active"]:must(all(initialized.get(t) is True for t in required),"actual initialized native source uniform")
        if o["film_noise"]["active"]:film+=1
        optic=r["actual_camera_optics"]
        if optic["active"]:
            must(expected and r["shot"] not in ("ready","result") and r["tire_framed"] and optic["authored_resource_unchanged"],"actual own physical camera")
            ph=optic["physical"];must(abs(ph["ev100"]-optic["authored_ev"])<.002 and abs(ph["fov"]-r["camera_fov"])<.01 and ph["focal_mm"]<=optic["frame_cap_mm"]+.002,"actual EV/focal/framing")
            if r["camera_type"]=="skate":must(abs(ph["focal_mm"]-18.)<.02 and ph["deep"] is True,"actual action focal 18mm and deep focus")
            if r["camera_type"]=="formation-drone":must(24.<=ph["focal_mm"]<=28.1 and ph["deep"] is True,"actual wide Formation focal and deep focus")
            if r["shot"] in ("chase-pin-motion","chase-scatter"):must(ph["deep"] is True,"actual widened deep optical coverage of displaced pins")
            active.add(r["camera_type"])
            if o["depth_of_field"]["active"]:
                f=o["depth_of_field"]["value"]
                must(r["camera_type"]=="manual-chase" and not f["deep"] and 45<=f["focal_mm"]<=50.1 and f["aperture_f"]<=4.2 and f["focus_distance_m"]>0 and abs(f["focal_mm"]-ph["focal_mm"])<.002,"actual selective focal/aperture/DOF correlation")
                selective+=1
        if r["shot"] in ("chase-pin-motion","chase-scatter"):
            must(r["maximum_pin_displacement_m"]>.07 and any(p["framed"] and p["visible"] and p["displacement_m"]>.07 for p in r["actual_pins"]),"actual on-sensor displaced pin")
    must(film>0,"actual film shader active on native frames")
    must((active=={"skate","formation-drone","manual-chase"} and selective>0) if expected else (not active and selective==0),"actual native optical mode activation parity")
    trace=[]
    for p in sorted(root.glob("actual*.jsonl")):
        trace.extend(json.loads(l,object_pairs_hook=unique) for l in p.read_text().splitlines() if l.strip())
    events=[r for r in trace if r["event"]=="rigid_contact" and r["data"].get("body","").startswith("Pin_") and r["data"].get("other","").startswith("Tire_")]
    launch=[r for r in trace if r["event"]=="launch" and r["data"].get("mode")=="bowling"]
    scored=[r for r in trace if r["event"]=="pin_down"]
    result=[r for r in trace if r["event"]=="bowling_result"]
    must(events and len(launch)==1 and len(scored)==10 and len({r["data"]["pin"] for r in scored})==10 and len(result)==1,"actual unique complete Jolt strike trace")
    first=events[0]
    motion=rows[SHOTS.index("chase-pin-motion")]
    must(0<=d["actual_contact_motion_tick"]-first["physics_tick"]<=80 and motion["physics_tick"]>=d["actual_contact_motion_tick"] and motion["physics_tick"]-d["actual_contact_motion_tick"]<=32,"actual physical contact and drawn motion interval")
    must(result[0]["data"]==d["actual_result"] and d["actual_result"]["pins"]==10 and d["actual_result"]["score"]==300 and d["actual_result"]["strike"] is True,"actual score result")
    return {"actual_draws":len(rows),"actual_active_camera_modes":sorted(active),"actual_selective_samples":selective,"film_shader_samples":film,
      "actual_contact_tick":first["physics_tick"],"actual_motion_capture_tick":motion["physics_tick"],"actual_launch_data":launch[0]["data"],
      "actual_score_result":result[0]["data"],"actual_scored_pin_data":[r["data"] for r in scored],
      "actual_contact_data":first["data"],"adapter":d["adapter"],"settings":settings,"active_lens_effects_not_visual_claim":d["lens_effects"]}

def main(argv=None):
    p=argparse.ArgumentParser();p.add_argument("--root",type=pathlib.Path,required=True);a=p.parse_args(argv)
    out={"runtime_review_source":RUNTIME,"native_technical_pass":False,"editorial_accepted":False,"public_showcase_eligible":False,"actual_wall_time_proven":False,"decoded_raster_visual_review_required":True,"arms":{},"errors":[]}
    for name in ("stock","positive"):
        try:out["arms"][name]=arm(a.root/name,name=="positive")
        except Exception as e:out["errors"].append(name+": "+str(e))
    try:
        s=out["arms"]["stock"];q=out["arms"]["positive"]
        must(s["adapter"]==q["adapter"] and s["settings"]==q["settings"],"A/B same actual native adapter/settings")
        must(s["actual_launch_data"]==q["actual_launch_data"] and s["actual_score_result"]==q["actual_score_result"] and s["actual_scored_pin_data"]==q["actual_scored_pin_data"],"actual fixed-step physical launch and unique pin result parity")
    except Exception as e:out["errors"].append("cross-arm parity: "+str(e))
    out["native_technical_pass"]=not out["errors"]
    (a.root/"bowling-native-comparison-verification.json").write_text(json.dumps(out,indent=2,allow_nan=False)+"\n")
    for e in out["errors"]:print("FAIL",e)
    print("BOWLING NATIVE ACTUAL STILL TECHNICAL",out["native_technical_pass"],"manual visual review pending")
    return int(not out["native_technical_pass"])
if __name__=="__main__":sys.exit(main())
