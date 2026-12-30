#!/usr/bin/env python3
"""Actual native existing village craft review, surveyed skyline source validation separate."""
import hashlib,json,pathlib,sys
import numpy as np
from PIL import Image
root=pathlib.Path(sys.argv[1]);arms=("stock","positive","negative");reports={};images={};device=set()
for arm in arms:
 p=root/arm;q=json.loads((p/"report.json").read_text());reports[arm]=q
 assert q["arm"]==arm and q["actual_craft"]==(arm=="positive") and q["actual_renderer"]=="forward_plus" and q["actual_driver"]=="vulkan" and q["actual_display"]=="X11" and q["failure_count"]==0 and q["saved_before"]==q["saved_after"] and q["no_launch_claim"] and not q["native_art_accepted"]
 assert q["actual_chalet"]=="TalwieseChalet2" and q["actual_skyline"]["source"]==621 and q["actual_skyline"]["exact_national_seating"] and q["actual_skyline"]["seated"]>0
 assert len(q["actual_chalet_physical"])>0 and len(q["actual_chalet_visual"])>0 and len(q["rows"])==3
 assert q["actual_south_placement"]["ok"]
 device.add((q["requested_cpu_index"],q["actual_adapter"]))
 for row in q["rows"]:
  name=row["name"];f=p/(name+".png");assert row==json.loads((p/(name+".json")).read_text()) and row["actual_full_frame_sha256"]==hashlib.sha256(f.read_bytes()).hexdigest() and row["framebuffer"]==[960,540] and row["logical"]==[1600.0,900.0] and row["actual_camera_current"]
  if name=="03-south-surveyed-vista":assert row["actual_sampled_terrain_los_min_gap_m"]>0
  i=Image.open(f);i.load();assert i.size==(960,540);images[arm,name]=np.asarray(i.convert("RGB"),dtype=np.int16)
assert len(device)==1 and len(images)==9
a,b,c=(reports[x] for x in arms)
for k in ("actual_chalet_physical","actual_skyline_geometry_sha256","actual_village_placement_attempts","actual_south_placement","environment","actual_settings","source_manifest_sha256","source_reference_sha256","saved_before","saved_after"):
 assert a[k]==b[k]==c[k],k
strip=lambda q,*keys:{k:v for k,v in q.items() if k not in keys}
assert strip(a["actual_skyline"],"build_ms")==strip(b["actual_skyline"],"build_ms")==strip(c["actual_skyline"],"build_ms")
assert a["actual_chalet_visual"]==c["actual_chalet_visual"] and a["actual_chalet_visual"]!=b["actual_chalet_visual"]
metrics=[]
for x,y,z in zip(a["rows"],b["rows"],c["rows"]):
 n=x["name"];assert x==z and strip(x,"actual_full_frame_sha256")==strip(y,"actual_full_frame_sha256"),n
 i,j,k=(images[arm,n] for arm in arms);assert np.array_equal(i,k),n
 d=np.abs(i-j);count=int(np.any(d>0,axis=2).sum())
 if n!="03-south-surveyed-vista":assert count>0,n
 metrics.append({"name":n,"changed_pixels":count,"mean_abs_rgb":float(d.mean()),"max_abs_rgb":int(d.max())})
print(json.dumps({"actual_adapter":next(iter(device)),"actual_images":len(images),"actual_source_skyline_buildings":a["actual_skyline"]["seated"],"actual_source_skyline_triangles":a["actual_skyline"]["rendered_triangles"],"actual_source_skyline_geometry_exact":True,"actual_fictional_chalet_physics_exact":True,"actual_stock_negative_pixels_exact":True,"metrics":metrics,"art_accepted":False,"physical_gpu_claim":False},indent=2))
print("SWISS_VILLAGE_CRAFT_NATIVE GREEN technical only")
