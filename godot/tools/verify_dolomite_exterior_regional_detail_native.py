#!/usr/bin/env python3
"""Actual native 2.5m exterior source geometry and fixed-view raster.
No art, geology, hardware FPS or physical-route acceptance inferred.
"""
import hashlib,json,pathlib,sys
import numpy as np
from PIL import Image
root=pathlib.Path(sys.argv[1])
arms=("stock","positive","negative")
stock_shader="res://shaders/dolomite_geographic_horizon.gdshader"
source_cases={
 "02-full-weight-visible-relief":([4096.875,5471.875],1681.7171875,1741.8295776367186),
 "03-positive-contrast-visible-relief":([4128.125,4803.125],1680.025,1669.9259399414063),
 "04-negative-contrast-visible-relief":([5365.625,2553.125],1815.5453125,1838.6839111328127)}
read=lambda p:json.loads(p.read_text())
def png(path,sha,expected):
    assert hashlib.sha256(path.read_bytes()).hexdigest()==sha
    im=Image.open(path);im.load();assert im.size==expected
    return np.asarray(im.convert("RGB"),dtype=np.int16)
devices=set();reports={};images={}
for arm in arms:
    folder=root/"views"/arm;r=read(folder/"report.json");reports[arm]=r
    assert r["arm"]==arm and r["actual_renderer"]=="forward_plus" and r["actual_driver"]=="vulkan"
    assert r["requested_cpu_index"]>=0 and r["actual_adapter"];devices.add((r["requested_cpu_index"],r["actual_adapter"]))
    assert not r["art_acceptance"] and not r["geology_claim"] and r["no_launch_score"] and r["failure_count"]==0 and r["saved_before"]==r["saved_after"]
    assert r["actual_settings"]=={"quality":2,"contact_shadows":False,"outdoor_atmosphere":0}
    assert r["actual_material"]["shader"]==stock_shader and len(r["actual_material"]["old_inputs"])==3
    g=r["actual_geometry"];assert len(g["rows"])==(47 if arm=="positive" else 32)
    assert sum(x["triangle_count"] for x in g["rows"].values())==g["triangles"]
    assert sum(x["vertices"] for x in g["rows"].values())==g["vertices"]
    if arm!="positive":assert g["triangles"]==502280 and g["vertices"]==260300
    m=r["actual_horizon_metrics"];assert m["mesh_count"]==len(g["rows"]) and ("regional_2p5m_detail" in m)==(arm=="positive")
    if arm=="positive":
        d=m["regional_2p5m_detail"];assert d["active"] and d["actual_replaced_40m_cells"]==675 and len(d["actual_patch_meshes"])==3
    assert len(r["actual_frames"])==4
    for f in r["actual_frames"]:
        assert f["framebuffer"]==[960,540] and f["logical"]==[1600.0,900.0] and f["draw_frames"]==32
        assert read(folder/(f["name"]+".json"))==f
        images[arm,f["name"]]=png(folder/(f["name"]+".png"),f["actual_png_sha256"],(960,540))
        if f["qa_fixed_exterior_view"]:
            xz,old_y,new_y=source_cases[f["name"]];p=f["actual_source_point"]
            assert p[0]==xz[0] and p[2]==xz[1] and abs(p[1]-3-(new_y if arm=="positive" else old_y))<.035
            los=f["actual_emitted_source_los"]
            assert los["actual_emitted_mesh_samples"]==100 and los["min_clearance_m"]>.15 and not los["raster_visibility_claim"]
            assert f["projected_source_pixel"] is not None
a,b,c=(reports[x] for x in arms)
for k in ("actual_physical_shapes","actual_targets","actual_parked_tire","actual_environment","actual_settings","saved_before","saved_after","actual_material"):
    assert a[k]==b[k]==c[k],("actual original invariant",k)
assert a["actual_geometry"]==c["actual_geometry"] and a["actual_horizon_metrics"]==c["actual_horizon_metrics"]
ar=a["actual_geometry"]["rows"];br=b["actual_geometry"]["rows"]
new=set(br)-set(ar);assert set(ar)<=set(br) and len(new)==15
assert all(x.startswith("GeographicRegional25m_") for x in new)
changed=[]
for k,v in ar.items():
    w=br[k]
    if v!=w:
        assert k.startswith("GeographicHorizonLOD_0_") and v["triangle_count"]>w["triangle_count"]
        assert v["vertex_normal_uv_sha256"]==w["vertex_normal_uv_sha256"] and v["vertices"]==w["vertices"]
        assert v["transform"]==w["transform"] and v["cast_shadow"]==w["cast_shadow"]
        changed.append(k)
assert changed
assert sum(ar[k]["triangle_count"]-br[k]["triangle_count"] for k in changed)==1350
assert abs(sum(ar[k]["area_xz"]-br[k]["area_xz"] for k in changed)-1080000)<.01
assert abs(sum(br[k]["area_xz"] for k in new)-1080000)<.01
assert len(devices)==1
metrics=[]
for i,f in enumerate(a["actual_frames"]):
    n=f["name"];p=b["actual_frames"][i];q=c["actual_frames"][i]
    assert f==q and np.array_equal(images["stock",n],images["negative",n]),(n,"stock/negative native scene drift")
    for k in ("name","camera","actual_projection_sha256","fov","near","far","actual_camera_attributes","logical","framebuffer","qa_fixed_exterior_view"):
        assert f[k]==p[k],(n,k,"fixed scene projection mismatch")
    d=np.abs(images["stock",n]-images["positive",n])
    row={"name":n,"changed_pixels":int(np.any(d>0,axis=2).sum()),"mean_abs_rgb":float(d.mean()),"max_abs_rgb":int(d.max()),"actual_source_points":[f["actual_source_point"],p["actual_source_point"]]}
    if f["qa_fixed_exterior_view"]:
        counts=[]
        for u in (f,p):
            x,y=u["projected_source_pixel"];assert 20<=x<940 and 20<=y<520
            box=d[y-20:y+21,x-20:x+21]
            counts.append({"projected_source_roi":[x-20,y-20,x+21,y+21],"changed_pixels":int(np.any(box>0,axis=2).sum())})
        assert all(x["changed_pixels"]>0 for x in counts),(n,"actual source geometry raster ROI no delta")
        row["actual_source_projected_rois"]=counts
    metrics.append(row)
print(json.dumps({"actual_adapter":next(iter(devices)),"native_real_stage_pngs":len(images),"actual_stock_negative_exact":True,"actual_original_collision_target_camera_material_invariants":True,"replaced_original_triangles":1350,"new_actual_triangles":sum(br[k]["triangle_count"] for k in new),"new_actual_meshes":len(new),"actual_fixed_visible_source_metrics":metrics,"art_accepted":False,"geology_claim":False,"hardware_fps_claim":False},indent=2))
print("DOLOMITE_EXTERIOR_2P5M_NATIVE_SOURCE_AND_RASTER GREEN (technical proof only)")
