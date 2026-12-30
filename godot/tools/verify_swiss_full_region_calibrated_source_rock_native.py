#!/usr/bin/env python3
"""Real native source-region material/exposure comparisons, technical gates only."""
import hashlib,json,pathlib,sys
import numpy as np
from PIL import Image
root=pathlib.Path(sys.argv[1]);prior=json.load(open(sys.argv[2]))
assert prior["official_run"]==52829667023 and prior["raw_archive_sha256"]=="3bc977f7fcbbd2deb09cfeae438e331e07ba17aee57f821b0afeeb84c09b0cdb"
arms=("stock","exposure","rock","both","negative")
exp={"stock":False,"exposure":True,"rock":False,"both":True,"negative":False}
rock={"stock":False,"exposure":False,"rock":True,"both":True,"negative":False}
reports={};images={};device=set()
read=lambda p:json.loads(p.read_text())
strip=lambda row,*ks:{k:v for k,v in row.items() if k not in ks}
for arm in arms:
 p=root/arm;q=read(p/"report.json");reports[arm]=q
 assert q["arm"]==arm and q["actual_renderer"]=="forward_plus" and q["actual_driver"]=="vulkan" and q["actual_display"]=="X11" and q["failure_count"]==0 and q["no_launch_claim"] and not q["native_art_accepted"]
 assert q["saved_before"]==q["saved_after"] and q["actual_settings"]=={"quality":2,"contact_shadows":False,"outdoor_atmosphere":0}
 assert q["environment"]["real_stage_exposure"]==[8.0,320.0 if exp[arm] else 640.0,100.0]
 assert q["source_manifest_sha256"]==prior["source_manifest_sha256"] and q["source_reference_sha256"]==prior["source_reference_sha256"]
 assert len(q["actual_scan_bindings"])==3 and len(q["rows"])==4
 for binding in q["actual_scan_bindings"].values():assert binding["dimensions"]==[2048,2048] and len(binding["source_sha256"])==64
 device.add((q["requested_cpu_index"],q["actual_adapter"]))
 for site,prev in zip(q["rows"],prior["rows"]):
  assert site["site"]==prev["site"] and site["source_point"]==prev["source_point"]
  g=site["geometry"];before=prev["geometry"]
  assert abs(g["height"]-before["height"])<.025 and abs(g["ray"]["height"]-g["height"])<.035 and g["surface_kind"]==before["surface_kind"] and g["source_active"]
  assert g["active"]<=10 and g["cache"]<=6 and len(g["mesh_rows"])==1 and g["mesh_rows"][0]["vertices"]==6561 and g["mesh_rows"][0]["indices"]==38400
  assert g["material"]==("res://shaders/swiss_geospatial_source_rock_review.gdshader" if rock[arm] else "res://shaders/swiss_geospatial.gdshader")
  for role in ("real_ready","fixed_inspection"):
   f=site[role];path=p/(f["name"]+".png")
   assert f==read(p/(f["name"]+".json")) and f["draw_frames"]==16 and f["logical"]==[1600.0,900.0] and f["framebuffer"]==[960,540] and f["actual_camera_current"]
   assert hashlib.sha256(path.read_bytes()).hexdigest()==f["actual_full_frame_sha256"]
   img=Image.open(path);img.load();assert img.size==(960,540)
   images[arm,site["site"],role]=np.asarray(img.convert("RGB"),dtype=np.int16)
   expected=(252.8395080566405 if exp[arm] else 505.679016113281) if role=="real_ready" else (320.0 if exp[arm] else 640.0)
   assert abs(f["attributes"]["inverse_shutter"]-expected)<.002
assert len(device)==1 and len(images)==40
base=reports["stock"]
metrics=[]
for arm in arms[1:]:
 q=reports[arm]
 assert q["actual_scan_bindings"]==base["actual_scan_bindings"]
 assert strip(q["environment"],"real_stage_exposure")==strip(base["environment"],"real_stage_exposure")
 for a,b in zip(base["rows"],q["rows"]):
  assert strip(a,"geometry","real_ready","fixed_inspection")==strip(b,"geometry","real_ready","fixed_inspection")
  assert strip(a["geometry"],"material")==strip(b["geometry"],"material")
  for role in ("real_ready","fixed_inspection"):
   x,y=a[role],b[role]
   assert strip(x,"attributes","actual_full_frame_sha256")==strip(y,"attributes","actual_full_frame_sha256")
   assert strip(x["attributes"],"inverse_shutter")==strip(y["attributes"],"inverse_shutter")
   i,j=images["stock",a["site"],role],images[arm,b["site"],role];d=np.abs(i-j);changed=int(np.any(d>0,axis=2).sum())
   if arm=="negative":assert changed==0 and x==y
   if exp[arm]:assert changed>0
   lum0=np.dot(i.astype(np.float64),[.2126,.7152,.0722]);lum1=np.dot(j.astype(np.float64),[.2126,.7152,.0722])
   metrics.append({"arm":arm,"site":a["site"],"role":role,"changed_pixels":changed,"mean_abs_rgb":float(d.mean()),"max_abs_rgb":int(d.max()),"actual_rgb_luma_median_stock":float(np.median(lum0)),"actual_rgb_luma_median_arm":float(np.median(lum1)),"actual_pixels_any_channel_255_stock":int(np.any(i==255,axis=2).sum()),"actual_pixels_any_channel_255_arm":int(np.any(j==255,axis=2).sum())})
assert any(m["arm"]=="rock" and m["role"]=="fixed_inspection" and m["changed_pixels"]>0 for m in metrics)
print(json.dumps({"actual_adapter":next(iter(device)),"actual_native_pngs":len(images),"actual_geometry_placement_ray_source_and_camera_exact_five_arms":True,"actual_scan_bindings_exact":True,"actual_stock_negative_pixels_exact":True,"actual_scene_metrics":metrics,"art_accepted":False,"geology_claim":False,"hardware_gpu_claim":False},indent=2))
print("SWISS_FULL_REGION_CALIBRATED_ROCK_NATIVE GREEN technical only")
