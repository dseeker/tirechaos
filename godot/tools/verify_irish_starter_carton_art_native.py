#!/usr/bin/env python3
"""Actual native cardboard art, original source physics and raw callback gates."""
import argparse,hashlib,json,math,pathlib,re
from verify_fragment_contact_sidecar import decode,verify_rows
from PIL import Image,ImageChops
def need(ok,msg):
 if not ok:raise ValueError(msg)
def normalized_trace(trace):
 # Established actual trace policy only: wall/setup timings and anonymous
 # engine allocation names are not simulation identities. Preserve all
 # physical, score, event order and nonbody payload.
 names={};bytype={};n=[]
 launch=next(x for x in trace if x["event"]=="launch")["physics_tick"]
 for row in trace:
  d=row["data"].copy();event=row["event"]
  if event in ("regional_upland_layout","regional_upland_stream"):
   for k in ("activation_max_ms","setup_ms"):d.pop(k,None)
  for k in ("body","source_actor"):
   value=d.get(k)
   if not isinstance(value,str):continue
   m=re.fullmatch(r"@([^@]+)@([0-9]+)",value)
   if m:
    typ=m.group(1)
    if value not in names:
     bytype[typ]=bytype.get(typ,0)+1;names[value]=f"@{typ}@anonymous-{bytype[typ]}"
    d[k]=names[value]
  n.append({"event":event,"relative_physics_tick":row["physics_tick"]-launch,"trial":row["trial"],"data":d})
 return n,bytype
def raw_identity(raw,launch):
 return [{k:v for k,v in x.items() if k not in ('raw_monotonic_usec','physics_tick')}|{'relative_physics_tick':x['physics_tick']-launch} for x in raw[1:-1]]
def read_arm(root,arm):
 p=root/arm;q=json.loads((p/'carton-art-capture.json').read_text())
 need(q["arm"]==arm and q["actual_feature"]==(arm=="positive") and q["failures"]==0 and q["renderer"]=="forward_plus" and q["display"]!="headless","actual source/native arm readback")
 need(len(q["actual_frames"])==120 and len(q["actual_physics_rows"])>350 and len(q["actual_screenshot_keys"])==7 and len(q["actual_first_fragment_receipt"]["physical"])==6 and q["actual_first_fragment_receipt"]["actual_fit"],"actual complete native solver, screenshot and six true fragment witness")
 need(q["actual_ready_count"]>0 and q["actual_ready_approved"]==(q["actual_ready_count"] if arm=="positive" else 0),"actual READY eligible material count")
 paths={k:p/(k+".png") for k in q["actual_screenshot_keys"]};need(set(paths)=={"ready","frame-000","frame-020","frame-033","frame-045","frame-065","frame-090"},"actual designated native frame indices")
 imgs={}
 for k,path in paths.items():
  im=Image.open(path);im.load();need(im.size==(1280,720),"actual viewport png")
  imgs[k]=im.convert("RGB")
 t=decode(p/'trace.jsonl');raw=decode(p/'trace.fragment-callback-order.jsonl');raw_receipt=verify_rows(t,raw)
 cam=decode(p/'trace.camera-render-order.jsonl');need(cam[0]["event"]=="session_start" and cam[-1]["event"]=="session_end" and len(cam)>2,"actual durable camera render sidecar complete")
 launch=next(x for x in t if x["event"]=="launch")["physics_tick"]
 return {"q":q,"imgs":imgs,"trace":normalized_trace(t),"raw":raw_identity(raw,launch),"raw_receipt":raw_receipt,"cam_rows":len(cam)}
def pixel_delta(a,b,box=None):
 if box:a=a.crop(box);b=b.crop(box)
 d=ImageChops.difference(a,b);n=0;strong=0;total=a.width*a.height
 for r,g,k in d.getdata():
  m=max(r,g,k);n+=m!=0;strong+=m>16
 return {"pixels":total,"changed_pixels":n,"strong_changed_pixels":strong,"strong_fraction":strong/max(1,total)}
def main():
 a=argparse.ArgumentParser();a.add_argument("root",type=pathlib.Path);a.add_argument("--output",type=pathlib.Path);a=a.parse_args()
 errors=[];strict=[];arms={};pairs={};raster={}
 for arm in ("stock","positive","negative"):
  try:arms[arm]=read_arm(a.root,arm)
  except Exception as e:errors.append(arm+": "+str(e))
 for l,r in (("stock","negative"),("stock","positive"),("negative","positive")):
  key=l+" vs "+r
  try:
   x,y=arms[l],arms[r];q,p=x["q"],y["q"]
   physical=all(q[k]==p[k] for k in ("actual_ready_physical","actual_physics_rows","actual_ready_camera","actual_frames","score","hit_ledger")) and q["actual_first_fragment_receipt"]["physical"]==p["actual_first_fragment_receipt"]["physical"]
   need(physical,"actual exact READY collision/mass, physical/canonical rendered samples, source fragments and score changed")
   legacy_art=q["actual_ready_visual"]==p["actual_ready_visual"] and q["actual_first_fragment_receipt"]["visual"]==p["actual_first_fragment_receipt"]["visual"]
   if l=="stock" and r=="negative":need(legacy_art,"actual stock/explicit negative legacy visual source changed")
   else:need(not legacy_art,"actual optional new source visual is absent")
   canonical=x["trace"]==y["trace"];raw=x["raw"]==y["raw"]
   if not canonical or not raw:strict.append(key+" original complete canonical/raw arrival identity RED")
   pairs[key]={"actual_physics_camera_score_exact":physical,"actual_visual_identity":legacy_art,"actual_complete_canonical_exact":canonical,"actual_original_fragment_raw_order_exact":raw,"raw_source_preservation":[x["raw_receipt"],y["raw_receipt"]],"actual_camera_raw_rows":[x["cam_rows"],y["cam_rows"]]}
   x0=x["imgs"]["frame-033"];y0=y["imgs"]["frame-033"]
   projected=q["actual_capture_fragment_projections"]["frame-033"]
   need(projected and any(z["actual_any_in_frustum"] for z in projected),"actual frame33 visible real fragment projection")
   need(projected==p["actual_capture_fragment_projections"]["frame-033"],"actual same camera-projected fragment geometry")
   visible=[z["actual_bbox_uv"] for z in projected if z["actual_any_in_frustum"]]
   u0=max(0,min(z[0] for z in visible));v0=max(0,min(z[1] for z in visible));u1=min(1,max(z[2] for z in visible));v1=min(1,max(z[3] for z in visible))
   box=(max(0,math.floor(u0*1280)),max(0,math.floor(v0*720)),min(1280,math.ceil(u1*1280)),min(720,math.ceil(v1*720)))
   need(box[2]>box[0] and box[3]>box[1],"actual projected fragment ROI")
   roi=pixel_delta(x0,y0,box);whole=pixel_delta(x0,y0)
   raster[key]={"actual_projected_roi":box,"actual_frame33_roi_difference":roi,"actual_frame33_full_difference":whole,"actual_all_frame_pixel_exact":all(pixel_delta(x["imgs"][k],y["imgs"][k])["changed_pixels"]==0 for k in x["imgs"])}
   if l=="stock" and r=="negative" and not raster[key]["actual_all_frame_pixel_exact"]:strict.append(key+" original native pixel identity RED")
   if r=="positive":need(roi["strong_changed_pixels"]>20,"actual visible source artwork not observed in frame33 fragment ROI")
  except Exception as e:errors.append(key+": "+str(e))
 out={"actual_native_source_physics_geometry_qualified":not errors and len(arms)==3 and len(pairs)==3 and len(raster)==3,"actual_original_strict_raw_pixel_identity":not errors and not strict,"actual_pairs":pairs,"actual_raster":raster,"errors":errors,"strict_errors":strict,"editorial_accepted":False,"public_release_eligible":False}
 s=json.dumps(out,indent=2,allow_nan=False);print(s)
 if a.output:a.output.write_text(s+"\n")
 return int(bool(errors or strict))
if __name__=="__main__":raise SystemExit(main())
