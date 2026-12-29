#!/usr/bin/env python3
"""Actual native Ring proof verifier, not editorial or hardware performance."""
import argparse,hashlib,json,math,pathlib,sys
from PIL import Image
RUNTIME="ed484457e1531aee27405ac164d1a3cc57544338"
BASE="a03888ca39db3a1d408dfcca55c02ece1f3dced8"
SHOTS=("ready","skate","formation","chase-approach","chase-arc","chase-descent","chase-encircled","skate-settle","result")
EFFECTS={"sun_flare","chromatic_aberration","distortion","depth_of_field","film_noise","lens_dirt"}
def unique(pairs):
 out={}
 for k,v in pairs:
  if k in out:raise ValueError("duplicate key "+k)
  out[k]=v
 return out
def read(p):return json.loads(p.read_text(),object_pairs_hook=unique)
def must(ok,label):
 if not ok:raise ValueError(label)
def vec(v):return isinstance(v,list) and len(v)==3 and all(isinstance(n,(int,float)) and not isinstance(n,bool) and math.isfinite(n) for n in v)
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def cross(a,b):return [a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]
def pose(p):
 must(isinstance(p,list) and len(p)==4 and all(vec(v) for v in p),"actual full pose")
 x,y,z=p[1:]
 must(all(abs(dot(b,b)-1)<.01 for b in (x,y,z)) and max(abs(dot(x,y)),abs(dot(x,z)),abs(dot(y,z)))<.01 and dot(cross(x,y),z)>.99,"actual basis")
def arm(root,expected):
 must((root/"exit-code.txt").read_text().strip()=="0","actual native process clean exit")
 log=(root/"console.log").read_text()
 must(not any(e in log for e in ("SCRIPT ERROR:","Parse Error:","Failed to load script")),"actual runtime script errors")
 d=read(root/"ring-native-review.json")
 must(d["review_only"] is True and d["editorial_accepted"] is False and d["promo_eligible"] is False and d["actual_app_wall_time_proven"] is False,"not marketing or real-time acceptance")
 must(d["runtime_review_source"]==RUNTIME and d["published_baseline"]==BASE and d["expected_optics"] is expected,"exact held runtime identity")
 must(d["renderer"]=="forward_plus" and d["driver"]=="vulkan" and d["adapter"] and d["engine"].startswith("4.8"),"actual native backend")
 must(d["native_technical_pass"] is True and d["failures"]==0 and d["checks"]>10,"actual native checks")
 settings=d["actual_settings"];must(settings["quality"]==2 and settings["film_look"] is True and settings["lens_strength"]==1. and settings["reduce_motion"] is False and settings["contact_shadows"] is False,"matching High actual settings")
 must(d["frame_size"]==[1280,720],"actual viewport")
 rows=d["frames"];must(tuple(r["shot"] for r in rows)==SHOTS,"actual matched scene shots")
 hashes=set();seen=None;active=set();paired=0;selective=0;film=0
 for i,r in enumerate(rows):
  must(r["index"]==i and r["path"]==f"{i:02}-{SHOTS[i]}.png","actual frame identity")
  path=root/r["path"]; digest=hashlib.sha256(path.read_bytes()).hexdigest()
  must(digest==r["sha256"] and digest not in hashes,"actual nonduplicate PNG hash");hashes.add(digest)
  with Image.open(path) as im:must(im.format=="PNG" and im.size==(1280,720),"actual PNG");im.verify()
  with Image.open(path) as im:im.load()
  must(r["draw_calls"]>0 and r["primitives"]>0 and 5<r["camera_fov"]<150 and abs(r["actual_state"]["time_scale"]-1.)<1e-6,"actual draw/fov/ordinary time")
  if seen is not None:must(r["process_frame"]>seen["process_frame"] and r["physics_tick"]>=seen["physics_tick"] and r["drawn_usec"]>seen["drawn_usec"],"actual chronological frames")
  seen=r;pose(r["actual_camera_pose"]);pose(r["actual_state"]["pole"])
  if r["actual_state"]["tire"] is not None:
   pose(r["actual_state"]["tire"]);must(vec(r["actual_state"]["velocity"]) and vec(r["actual_state"]["angular"]),"actual rigid body")
   must(r["actual_bore"]["actual_open_wall_boxes"]==24 and abs(r["actual_bore"]["actual_inner_radius"]-.4275)<.002,"actual open collision bore")
  if r["shot"] not in ("ready","result"):
   camera_label={"skate":"SKATE CAM","formation-drone":"FORMATION","manual-chase":"CHASE"}[r["camera_type"]]
   must(r["actual_hud_status"].endswith(camera_label),"actual frame HUD camera matches source")
  o=r["lens_effects"];must(EFFECTS<=set(o),"actual optics observer")
  for k in EFFECTS:
   e=o[k];must(isinstance(e["active"],bool) and isinstance(e["implemented"],bool) and e["source"] and (not e["active"] or e["implemented"]),"actual active effect source")
  initialized=o.get("actual_uniform_initialized",{})
  for k,required in {"film_noise":("film_grade_strength","reduced_backend"),"distortion":("distortion",),"chromatic_aberration":("strength",)}.items():
   if o[k]["active"]:must(all(initialized.get(t) is True for t in required),"actual initialized native source uniform")
  if o["film_noise"]["active"]:film+=1
  optic=r["actual_camera_optics"]
  if optic["active"]:
   must(expected and r["shot"] not in ("ready","result") and r["tire_framed"] and optic["authored_resource_unchanged"],"actual native physical lens ownership and tire frame")
   ph=optic["physical"];must(abs(ph["ev100"]-optic["authored_ev"])<.002 and abs(ph["fov"]-r["camera_fov"])<.01 and ph["focal_mm"]<=optic["frame_cap_mm"]+.002,"actual EV/focal/safe cap")
   active.add(r["camera_type"])
   if r["camera_type"]=="skate":must(abs(ph["focal_mm"]-18.)<.02 and ph["deep"] is True,"actual action 18mm and deep")
   if r["camera_type"]=="formation-drone":must(ph["deep"] is True and 24.<=ph["focal_mm"]<=28.1,"actual Formation wide deep")
   if optic["plan"].get("paired_required",False):
    must(ph["deep"] is True and r["pole_framed"] and r["tire_framed"],"actual paired target in sensor and deep focus");paired+=1
   if o["depth_of_field"]["active"]:
    v=o["depth_of_field"]["value"];must(r["camera_type"]=="manual-chase" and not v["deep"] and 45<=v["focal_mm"]<=50.1 and v["aperture_f"]<=4.2 and abs(v["focal_mm"]-ph["focal_mm"])<.002,"actual selective focal/aperture and DOF correlation");selective+=1
  if r["shot"]=="chase-encircled":
   b=r["actual_bore"];must(b["center_distance"]<.20 and b["actual_radial_clearance"]>0 and r["actual_state"]["hold"]>.0 and r["flatness"]>.88 and r["speed_mps"]<.65 and r["pole_framed"] and r["tire_framed"],"actual physical encirclement and real paired framing")
 must(film>0,"actual native film source active")
 must((active=={"skate","formation-drone","manual-chase"} and paired>0) if expected else (not active and paired==0 and selective==0),"actual safe native lens activation and paired context")
 # A selective native source sample is reported only when real; no claim
 # or forced lens merely to satisfy the camera variety requirement.
 trace=[]
 for p in sorted(root.glob("actual*.jsonl")):trace.extend(json.loads(l,object_pairs_hook=unique) for l in p.read_text().splitlines() if l.strip())
 launch=[r for r in trace if r["event"]=="advanced_launch" and r["data"].get("mode")=="RING TOSS EXTREME"]
 result=[r for r in trace if r["event"]=="advanced_result"]
 must(len(launch)==1 and len(result)==1,"actual unique complete public toss trace")
 shot=launch[0]["data"]
 must(shot["power"]==10.75 and shot["pitch"]==55. and shot["aim"]==0. and shot["offset"]==0. and shot["radius"]==.75 and shot["width"]==.24,"real physical launch controls")
 rr=result[0]["data"];must(rr==d["actual_result"] and rr["landed"] is True and rr["combo"]==1 and rr["score"]==rr["points"]==100 and rr["distance"]<.20 and rr["flatness"]>.88,"actual natural solver score/encirclement")
 must(d["actual_final_bore"]["actual_radial_clearance"]>0.,"actual final open-bore clearance")
 return {"actual_draws":len(rows),"actual_active_camera_modes":sorted(active),"paired_deep_samples":paired,"selective_samples":selective,"film_shader_samples":film,"actual_launch":shot,"actual_result":rr,"actual_frames_physics":[{"shot":r["shot"],"tick":r["physics_tick"],"state":r["actual_state"],"bore":r["actual_bore"]} for r in rows],"adapter":d["adapter"],"settings":settings,"active_lens_effects_not_visual_claim":d["lens_effects"]}
def main(argv=None):
 p=argparse.ArgumentParser();p.add_argument("--root",type=pathlib.Path,required=True);a=p.parse_args(argv)
 out={"runtime_review_source":RUNTIME,"native_technical_pass":False,"editorial_accepted":False,"public_showcase_eligible":False,"actual_wall_time_proven":False,"decoded_raster_visual_review_required":True,"arms":{},"errors":[]}
 for name in ("stock","positive"):
  try:out["arms"][name]=arm(a.root/name,name=="positive")
  except Exception as e:out["errors"].append(name+": "+str(e))
 try:
  s=out["arms"]["stock"];q=out["arms"]["positive"]
  must(s["adapter"]==q["adapter"] and s["settings"]==q["settings"],"A/B same actual native adapter/settings")
  must(s["actual_launch"]==q["actual_launch"] and s["actual_result"]==q["actual_result"] and s["actual_frames_physics"]==q["actual_frames_physics"],"actual fixed-step physical launch, real frame bodies and result parity")
 except Exception as e:out["errors"].append("cross-arm parity: "+str(e))
 out["native_technical_pass"]=not out["errors"]
 (a.root/"ring-native-comparison-verification.json").write_text(json.dumps(out,indent=2,allow_nan=False)+"\n")
 for e in out["errors"]:print("FAIL",e)
 print("RING NATIVE ACTUAL STILL TECHNICAL",out["native_technical_pass"],"manual visual review pending")
 return int(not out["native_technical_pass"])
if __name__=="__main__":sys.exit(main())
