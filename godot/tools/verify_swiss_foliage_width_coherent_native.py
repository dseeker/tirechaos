#!/usr/bin/env python3
"""Actual native original source tree width continuity, fixed world/tire/camera QA."""
import hashlib,json,pathlib,sys
import numpy as np
from PIL import Image
root=pathlib.Path(sys.argv[1]);arms=("stock","positive","negative");reports={};images={};device=set()
for arm in arms:
 p=root/arm;q=json.loads((p/"report.json").read_text());reports[arm]=q
 assert q["arm"]==arm and q["actual_renderer"]=="forward_plus" and q["actual_driver"]=="vulkan" and q["actual_display"]=="X11" and q["failure_count"]==0 and q["saved_before"]==q["saved_after"] and q["no_launch_claim"] and not q["native_art_accepted"]
 assert q["actual_actual_placement"]["ok"] and .65<=q["actual_picked_site"]["width"]<=.80 and q["actual_trunk"]["layer"]==1 and q["actual_trunk"]["radius"]>0
 assert len(q["actual_lods"])==3 and len(q["rows"])==4
 device.add((q["requested_cpu_index"],q["actual_adapter"]))
 for i,row in enumerate(q["rows"]):
  name=row["name"];f=p/(name+".png");assert row==json.loads((p/(name+".json")).read_text()) and row["actual_full_frame_sha256"]==hashlib.sha256(f.read_bytes()).hexdigest() and row["framebuffer"]==[960,540] and row["actual_camera_current"]
  assert row["logical"]==([1600.0,900.0] if i==0 else [960.0,540.0])
  im=Image.open(f);im.load();assert im.size==(960,540);images[arm,name]=np.asarray(im.convert("RGB"),dtype=np.int16)
assert len(device)==1 and len(images)==12
a,b,c=(reports[x] for x in arms)
for k in ("actual_original_tree_sites_sha256","actual_picked_site","actual_actual_placement","actual_attempts","actual_trunk","actual_original_tire","environment","actual_settings","source_manifest_sha256","source_reference_sha256","saved_before","saved_after"):
 assert a[k]==b[k]==c[k],k
strip=lambda q,*keys:{k:v for k,v in q.items() if k not in keys}
width=a["actual_picked_site"]["width"];metrics=[]
for i,(x,y,z) in enumerate(zip(a["actual_lods"],b["actual_lods"],c["actual_lods"])):
 assert x==z and x["actual_fresh_viewport"] and y["actual_fresh_viewport"]
 assert strip(x,"actual_transform","actual_axis_scale","projected_logical_aabb_width")==strip(y,"actual_transform","actual_axis_scale","projected_logical_aabb_width")
 assert x["actual_transform"][0]==y["actual_transform"][0] and x["actual_transform"][2]==y["actual_transform"][2]
 if i<2:
  assert abs(y["actual_axis_scale"][0]-x["actual_axis_scale"][0]*width)<1e-5 and abs(y["actual_axis_scale"][2]-x["actual_axis_scale"][2]*width)<1e-5 and y["actual_axis_scale"][1]==x["actual_axis_scale"][1]
  assert y["projected_logical_aabb_width"]<x["projected_logical_aabb_width"]
 else:assert x==y
for i,(x,y,z) in enumerate(zip(a["rows"],b["rows"],c["rows"])):
 n=x["name"];assert x==z and strip(x,"actual_full_frame_sha256")==strip(y,"actual_full_frame_sha256"),n
 i0,j,k=(images[arm,n] for arm in arms);assert np.array_equal(i0,k),n
 d=np.abs(i0-j);count=int(np.any(d>0,axis=2).sum())
 if i in (1,2):assert count>0,n
 if i==3:assert count==0,n
 metrics.append({"name":n,"changed_pixels":count,"mean_abs_rgb":float(d.mean()),"max_abs_rgb":int(d.max())})
print(json.dumps({"actual_adapter":next(iter(device)),"actual_images":len(images),"actual_source_site":a["actual_picked_site"],"actual_source_width":width,"actual_source_tree_site_sha256":a["actual_original_tree_sites_sha256"],"actual_physical_trunk_exact":True,"actual_far_width_and_pixels_exact":True,"actual_stock_negative_pixels_exact":True,"actual_lod_widths":[{"name":x["name"],"stock_projected_width":x["projected_logical_aabb_width"],"positive_projected_width":y["projected_logical_aabb_width"]} for x,y in zip(a["actual_lods"],b["actual_lods"])],"metrics":metrics,"art_accepted":False,"physical_root_collider_equivalence_claim":False,"all_game_lod_pop_claim":False,"physical_gpu_claim":False},indent=2))
print("SWISS_FOLIAGE_WIDTH_COHERENT_NATIVE GREEN technical only")
