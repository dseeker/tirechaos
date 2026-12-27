"""Actual native 720p source low cover matched-pose physical and spatial evidence."""
import argparse,hashlib,json,math
from pathlib import Path
from PIL import Image
import numpy as np
ap=argparse.ArgumentParser();ap.add_argument("capture");ap.add_argument("--prior",required=True);ap.add_argument("--original",required=True);ap.add_argument("--measured",required=True);ap.add_argument("--out",required=True);a=ap.parse_args();p=Path(a.capture)
d=json.loads((p/"last-light-moving-review.json").read_text());prior=json.loads((Path(a.prior)/"last-light-moving-review.json").read_text())
assert d["renderer"]=="forward_plus" and d["driver"]=="vulkan" and d["software"] and d["actual_legal_launch"] and d["actual_free_explore_no_record"] and d["actual_scan_enabled"] and d["low_cover_capture"] and d["settled_pair"]
assert d["start_xz_m"]==[3623.0,900.5] and d["heading_deg"]==310. and d["requested_legal_power_mps"]==5.
assert prior["source_sha"]=="d3d4e655f7704e1c473bb2973ebf75dc46ec4625" and len(d["physical_ticks"])==len(prior["physical_ticks"])==24 and d["actual_contact_frames"]>0
for x,y in zip(prior["physical_ticks"],d["physical_ticks"]):
 assert all(x[k]==y[k] for k in ("index","physics_tick","tire","velocity","angular_velocity","basis","score","hits","path_m","camera","actual_surface_contact")),(x["index"],x["tire"],y["tire"])
old=np.array(Image.open(a.original).convert("RGB")).astype(int);new=np.array(Image.open(a.measured).convert("RGB")).astype(int)
assert hashlib.sha256(old.astype(np.uint8).tobytes()).hexdigest()=="ee23af0eec67667873cca1ce626f40028bd9364cf7031f1c92dc6eb91d3385cf"
assert hashlib.sha256(new.astype(np.uint8).tobytes()).hexdigest()=="595da1b77ade5f095cc10bf0bfcc78f234918adf1441355adbf8ca7fde8db5ec"
def source_at(p):
 x=math.floor((p[0]-3520)*10);y=math.floor((p[2]-800)*10)
 assert 0<=x<1600 and 0<=y<1600
 return old[y,x],new[y,x]
def im(name,sha):
 f=p/name;assert hashlib.sha256(f.read_bytes()).hexdigest()==sha
 with Image.open(f) as i:assert i.size==(1280,720);return np.array(i.convert("RGB")).astype(np.int16)
metrics=[]
for f,w in zip(d["frames"],d["source_readiness_witnesses"]):
 b=f["same_pose_low_cover"];s=b["source"];t=s["turf_density"];bend=b["source_bend"]
 assert b["same_actual_body_camera"] and b["same_source_seats"]==w["source_positions_sha"] and w["actual_body_unchanged"] and w["source_settled"]
 assert s["enabled"] and s["physical_colliders"]==0 and 0<s["actual_source_sites"]<=36 and s["source_variant_count"]>=2 and s["actual_source_plant_triangles"]>0
 assert t["enabled"] and t["physical_colliders"]==0 and t["actual_near_extra_roots"]==len(t["root_samples"]) and t["max_extra_per_cell"]<=160 and t["actual_global_root_cap"]==18500
 assert all(m["shader"].endswith("swiss_source_low_plant_pbr.gdshader") and ("fern_02" in m["source_albedo"] or "weed_plant_02" in m["source_albedo"]) and m["source_press_count"]==bend["live_marks"] for m in s["source_bindings"])
 for row in s["actual_source_roots"]:
  o,n=source_at(row["root"]);assert o[0]==n[0]==0 and n[1]/255>=.23 and (n[1]-o[1])/255>=.18-1e-6 and abs((n[1]-o[1])/255-row["support"])<1e-5
  assert .119<=row["height_m"]<=.291
 for root in t["root_samples"]:
  o,n=source_at(root);assert o[0]==n[0]==0 and n[1]/255>=.23 and (n[1]-o[1])/255>=.18-1e-6
 assert bend["no_contact_stamps"]==0 and bend["physical_colliders"]==0
 assert f["draws"]<=b["before_draws"]+12 and f["primitives"]<=b["before_primitives"]+2000000
 x=im(b["before_name"],b["before_sha256"]);y=im(f["name"],f["sha256"]);delta=np.max(np.abs(x-y),axis=2)
 roi=np.zeros((720,1280),dtype=bool)
 for u,v in b["extra_root_uv"]:
  px=int(u*1280);py=int(v*720);roi[max(0,py-100):min(720,py+20),max(0,px-55):min(1280,px+55)]=True
 metrics.append({"frame":f["index"],"physical_contact":f["actual_surface_contact"],"extra_native_model_roots":s["actual_source_sites"],"extra_native_blade_roots":t["actual_near_extra_roots"],"visible_extra_source_roots":len(b["extra_root_uv"]),"actual_source_press_roots":bend["actual_affected_source_seats"],"actual_low_model_press_roots":bend["actual_affected_low_source_roots"],"local_changed_pixels_gt10":int(((delta>10)&roi).sum()),"local_roi_pixels":int(roi.sum()),"extra_draws":f["draws"]-b["before_draws"],"extra_primitives":f["primitives"]-b["before_primitives"]})
assert any(m["extra_native_blade_roots"]>0 and m["visible_extra_source_roots"]>0 and m["local_changed_pixels_gt10"]>50 for m in metrics)
Path(a.out).write_text(json.dumps({"exact_prior_native_route_physical_camera_all24":True,"actual_frames":metrics,"visual_acceptance":"Human source screenshot review required. Authored source species on measured returns, not species survey or hardware FPS claim."},indent=2))
print("Actual measured low source grass/fern/weed native same-pose proof passed.")
