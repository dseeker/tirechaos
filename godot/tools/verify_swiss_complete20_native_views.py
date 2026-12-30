#!/usr/bin/env python3
"""Actual native 256 measured visual meshes, exact physical source solver parity."""
import hashlib,json,pathlib,sys
import numpy as np
from PIL import Image
root=pathlib.Path(sys.argv[1]);arms=("stock","positive","negative")
reports={};routes={};images={};device=set()
for arm in arms:
 p=root/arm;q=json.loads((p/"report.json").read_text());reports[arm]=q
 assert q["arm"]==arm and q["actual_renderer"]=="forward_plus" and q["actual_driver"]=="vulkan" and q["actual_display"]=="X11" and q["failure_count"]==0 and q["saved_before"]==q["saved_after"] and q["actual_parked_views"] and q["actual_solver_prefix"] and not q["actual_terminal_claim"] and not q["native_art_accepted"]
 assert q["actual_native_quality"]["scale"]==1.0 and q["actual_native_quality"]["taa"]
 m=q["actual_coarse"];assert m==json.loads((p/"actual-coarse-source-witness.json").read_text())
 assert m["raw_analytic_pond_tiles"]==[[5,7],[6,7],[10,7],[14,8],[14,9],[11,15]] and m["raw_analytic_y_mismatches"]>0 and m["raw_analytic_nonpond_mismatches"]==0 and m["raw_analytic_max_y_m"]>0
 assert [r["tile"] for r in m["rows"] if r["raw_analytic_y_mismatches"]>0]==m["raw_analytic_pond_tiles"]
 assert all(r["actual_typed_vertex_mismatches"]==r["raw_analytic_nonpond_mismatches"]==0 for r in m["rows"])
 assert sum(r["raw_analytic_y_mismatches"] for r in m["rows"])==m["raw_analytic_y_mismatches"] and max(r["raw_analytic_max_y_m"] for r in m["rows"])==m["raw_analytic_max_y_m"]
 expected=(1343488,3244032,45219840) if arm=="positive" else (376832,933888,12779520)
 assert (m["actual_vertices"],m["actual_indices"],m["actual_raw_array_bytes"])==expected and m["actual_normals"]==expected[0] and len(m["rows"])==256 and m["actual_seams"]==480 and m["actual_max_seam_m"]==0.0 and len(m["actual_root_samples"])==768 and len(m["actual_real_inactive_tree_roots"])>0
 assert all(r["actual_stride"]==(2 if arm=="positive" else 4) and r["actual_vertices"]==(5248 if arm=="positive" else 1472) and r["actual_indices"]==(12672 if arm=="positive" else 3648) for r in m["rows"])
 assert all(abs(r["actual_mesh_y"]-r["actual_root_seat_y"])<.015 for r in m["actual_root_samples"])
 assert all(abs(r["actual_mesh_y"]-r["actual_visual_root"][1])<.03 for r in m["actual_real_inactive_tree_roots"])
 f=p/"actual-native-solver-route.json";assert hashlib.sha256(f.read_bytes()).hexdigest()==q["actual_solver_route_sha256"];routes[arm]=json.loads(f.read_text());assert len(routes[arm]["rows"])==600 and routes[arm]["actual_render_loop_suppressed"] and routes[arm]["actual_ordinary_legal_launch"] and not routes[arm]["actual_terminal_claim"]
 device.add((q["requested_cpu_index"],q["actual_adapter"]))
 for site in q["rows"]:
  assert site["geometry"]["source_active"] and site["geometry"]["mesh_rows"][0]["vertices"]==6561 and site["geometry"]["mesh_rows"][0]["indices"]==38400
  for role in ("real_ready","fixed_inspection"):
   r=site[role];f=p/(r["name"]+".png");assert r==json.loads((p/(r["name"]+".json")).read_text()) and r["actual_full_frame_sha256"]==hashlib.sha256(f.read_bytes()).hexdigest() and r["framebuffer"]==[960,540] and r["logical"]==[1600.0,900.0] and r["actual_camera_current"]
   im=Image.open(f);im.load();assert im.size==(960,540);images[arm,site["site"],role]=np.asarray(im.convert("RGB"),dtype=np.int16)
assert len(device)==1 and len(images)==24
a,b,c=(reports[x] for x in arms)
for k in ("actual_native_quality","environment","actual_settings","source_manifest_sha256","source_reference_sha256","saved_before","saved_after"):
 assert a[k]==b[k]==c[k],k
assert a["actual_coarse"]==c["actual_coarse"] and routes["stock"]==routes["positive"]==routes["negative"]
assert all(x["actual_mesh_sha256"]!=y["actual_mesh_sha256"] for x,y in zip(a["actual_coarse"]["rows"],b["actual_coarse"]["rows"]))
ar=a["actual_coarse"]["actual_root_samples"];br=b["actual_coarse"]["actual_root_samples"]
assert all(x["tile"]==y["tile"] and x["local"]==y["local"] for x,y in zip(ar,br))
at=a["actual_coarse"]["actual_real_inactive_tree_roots"];bt=b["actual_coarse"]["actual_real_inactive_tree_roots"]
assert len(at)==len(bt) and all(x["tile"]==y["tile"] and x["site"]==y["site"] and x["point"]==y["point"] for x,y in zip(at,bt))
strip=lambda q,*keys:{k:v for k,v in q.items() if k not in keys}
metrics=[]
for x,y,z in zip(a["rows"],b["rows"],c["rows"]):
 assert x==z and strip(x,"real_ready","fixed_inspection")==strip(y,"real_ready","fixed_inspection")
 for role in ("real_ready","fixed_inspection"):
  r,t,v=(q[role] for q in (x,y,z));assert r==v and strip(r,"actual_full_frame_sha256")==strip(t,"actual_full_frame_sha256")
  i,j,k=(images[arm,x["site"],role] for arm in arms);assert np.array_equal(i,k)
  d=np.abs(i-j);metrics.append({"site":x["site"],"role":role,"changed_pixels":int(np.any(d>0,axis=2).sum()),"mean_abs_rgb":float(d.mean()),"max_abs_rgb":int(d.max())})
assert any(m["changed_pixels"]>0 for m in metrics)
print(json.dumps({"actual_adapter":next(iter(device)),"actual_images":len(images),"actual_all256_meshes":True,"actual_all480_seams":True,"actual_raw_analytic_pond_representation":{arm:{k:v for k,v in reports[arm]["actual_coarse"].items() if k.startswith("raw_analytic_")} for arm in arms},"actual_real_inactive_tree_roots":len(at),"actual_root_height_changes":sum(abs(x["actual_mesh_y"]-y["actual_mesh_y"])>1e-6 for x,y in zip(at,bt)),"actual_solver_rows":600,"actual_native_solver_exact_all3":True,"actual_coarse_raw_array_bytes":[a["actual_coarse"]["actual_raw_array_bytes"],b["actual_coarse"]["actual_raw_array_bytes"]],"actual_renderer_memory_diagnostics":{arm:reports[arm]["actual_native_memory"] for arm in arms},"metrics":metrics,"art_accepted":False,"physical_gpu_performance_claim":False},indent=2))
print("SWISS_COMPLETE20_NATIVE GREEN technical only")
