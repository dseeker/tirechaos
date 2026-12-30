#!/usr/bin/env python3
"""Actual native shader first-draw and real matched Dolomite source views.
No art, geology, hardware FPS or physical-route acceptance inferred.
"""
import hashlib,json,pathlib,sys
import numpy as np
from PIL import Image
root=pathlib.Path(sys.argv[1]);prior=json.loads(pathlib.Path(sys.argv[2]).read_text())
assert prior["actual_source_commit"]=="a8838bbc3db9cdc540c78304a8f847c0c1d6f377" and prior["actual_all_three_identical"] and prior["actual_all_three_assertions"]==87
raw_sha="6152ab3ef6b050bacaaebb832e2b7e9403055a058a93e8642bc312b68d8ad872"
stock_shader="res://shaders/dolomite_geographic_horizon.gdshader"
review_shader="res://shaders/dolomite_geographic_horizon_optical_cliff_review.gdshader"
arms=("stock","positive","negative")
read=lambda p:json.loads(p.read_text())
def png(path,sha,expected):
    assert hashlib.sha256(path.read_bytes()).hexdigest()==sha
    im=Image.open(path);im.load();assert im.size==expected
    return np.asarray(im.convert("RGB"),dtype=np.int16)
devices=set()
def native(r,arm):
    assert r["arm"]==arm and r["actual_renderer"]=="forward_plus" and r["actual_driver"]=="vulkan"
    assert r["requested_cpu_index"]>=0 and r["actual_adapter"];devices.add((r["requested_cpu_index"],r["actual_adapter"]))
pre_reports={};pre_images={}
for arm in arms:
    folder=root/"preflight"/arm;r=read(folder/"report.json");native(r,arm);pre_reports[arm]=r
    assert r["actual_native_scratch_only"] and not r["art_acceptance"] and r["failures"]==0 and len(r["rows"])==3
    assert r["shader"]==(review_shader if arm=="positive" else stock_shader)
    assert r["actual_texture_base_mip_sha"]==(raw_sha if arm=="positive" else "")
    assert len(r["actual_scan_bindings"])==(3 if arm=="positive" else 0)
    for row in r["rows"]:
        assert row["framebuffer"]==[320,180]
        pre_images[arm,row["name"]]=png(folder/(row["name"]+".png"),row["sha256"],(320,180))
a,b,c=(pre_reports[x] for x in arms)
pre_metrics=[]
for idx,row in enumerate(a["rows"]):
    n=row["name"];x,y,z=(pre_images[arm,n] for arm in arms)
    assert np.array_equal(x,z) and a["rows"][idx]==c["rows"][idx],(n,"stock/negative first draw drift")
    assert a["rows"][idx]["source_rgba"]==b["rows"][idx]["source_rgba"] and a["rows"][idx]["source_pixel"]==b["rows"][idx]["source_pixel"]
    diff=np.abs(x-y)
    if n.startswith("01"):assert np.any(diff>0),(n,"actual positive material no first-draw delta")
    else:assert np.array_equal(x,y),(n,"actual dark/unknown scratch drawing unintentionally changed")
    pre_metrics.append({"name":n,"changed_pixels":int(np.any(diff>0,axis=2).sum()),"mean_abs_rgb":float(diff.mean())})
reports={};images={}
for arm in arms:
    folder=root/"views"/arm;r=read(folder/"report.json");native(r,arm);reports[arm]=r
    assert not r["art_acceptance"] and not r["geology_claim"] and r["no_launch_score"] and r["failure_count"]==0 and r["saved_before"]==r["saved_after"]
    assert r["actual_settings"]=={"quality":2,"contact_shadows":False,"outdoor_atmosphere":0}
    assert r["actual_geometry"]["triangles"]==502280 and r["actual_geometry"]["vertices"]==260300 and len(r["actual_geometry"]["rows"])==32
    m=r["actual_material"];assert m["shader"]==(review_shader if arm=="positive" else stock_shader)
    assert m["actual_optical_base_mip_sha"]==(raw_sha if arm=="positive" else "")
    assert len(m["actual_scan_bindings"])==(3 if arm=="positive" else 0)
    assert len(m["actual_source_samples"])==(3 if arm=="positive" else 0)
    assert len(r["actual_frames"])==4
    for f in r["actual_frames"]:
        assert f["framebuffer"]==[960,540] and f["logical"]==[1600.0,900.0] and f["draw_frames"]==32
        assert read(folder/(f["name"]+".json"))==f
        images[arm,f["name"]]=png(folder/(f["name"]+".png"),f["actual_png_sha256"],(960,540))
a,b,c=(reports[x] for x in arms)
for k in ("actual_geometry","actual_physical_shapes","actual_targets","actual_parked_tire","actual_environment","actual_settings","saved_before","saved_after"):
    assert a[k]==b[k]==c[k],("actual original invariant",k)
assert a["actual_material"]["old_inputs"]==b["actual_material"]["old_inputs"]==c["actual_material"]["old_inputs"]
assert a["actual_material"]==c["actual_material"]
assert len(devices)==1
metrics=[]
for i,f in enumerate(a["actual_frames"]):
    n=f["name"];p=b["actual_frames"][i];q=c["actual_frames"][i]
    assert f==q and np.array_equal(images["stock",n],images["negative",n]),(n,"stock/negative native scene drift")
    for k in ("camera","actual_projection_sha256","fov","near","far","actual_camera_attributes","logical","framebuffer","actual_source_point","projected_source_pixel","qa_fixed_exterior_view"):
        assert f[k]==p[k],(n,k,"fixed scene projection/source mismatch")
    d=np.abs(images["stock",n]-images["positive",n])
    row={"name":n,"changed_pixels":int(np.any(d>0,axis=2).sum()),"mean_abs_rgb":float(d.mean()),"max_abs_rgb":int(d.max()),"actual_source_point":f["actual_source_point"]}
    if f["qa_fixed_exterior_view"]:
        assert f["actual_stock40_source_los"]==p["actual_stock40_source_los"] and f["actual_stock40_source_los"]["min_clearance_m"]>.15 and f["projected_source_pixel"] is not None
        x,y=f["projected_source_pixel"];assert 20<=x<940 and 20<=y<520
        box=d[y-20:y+21,x-20:x+21];row["actual_projected_source_roi"]=[x-20,y-20,x+21,y+21]
        row["actual_source_roi_changed_pixels"]=int(np.any(box>0,axis=2).sum())
        assert row["actual_source_roi_changed_pixels"]>0,(n,"no actual raster source-point material difference")
    metrics.append(row)
print(json.dumps({"actual_adapter":next(iter(devices)),"preflight_actual_scratch_pngs":len(pre_images),"native_real_stage_pngs":len(images),"actual_geometry_all32_exact":True,"actual_collision_target_camera_invariants":True,"preflight_metrics":pre_metrics,"fixed_visible_source_metrics":metrics,"art_accepted":False,"geology_claim":False,"hardware_fps_claim":False},indent=2))
print("DOLOMITE_OPTICAL_CLIFF_NATIVE_SOURCE_AND_RASTER GREEN (technical proof only)")
