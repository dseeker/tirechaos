#!/usr/bin/env python3
"""Independent actual native matched source visual proof, not art acceptance."""
import hashlib, json, pathlib, sys
import numpy as np
from PIL import Image
root=pathlib.Path(sys.argv[1])
arms=("stock","positive","negative")
site_names=("WN","EN","WS","ES")
prior=json.loads(pathlib.Path(sys.argv[2]).read_text())
assert prior["exact_qa_commit"]=="63bb977baca0ab45cc0e1b1623e0d8b5b2ad4675" and prior["actual_legal_route_contexts"]==12 and prior["actual_trace_samples"]==7200 and prior["stock_negative_actual_trace_physics_exact_all_four"]
photo="3777fef1380e6d4a1aa552cea9ff674b9a65e39db4f9719cb73b5037d1c4dd67"
source="dbc03dd5e6387efba6578b5549443cd5d0597884458f20528f65a8616ad60c46"
read=lambda p:json.loads(p.read_text())
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
reports={};frames={}
for arm in arms:
    folder=root/arm
    r=read(folder/"report.json");reports[arm]=r
    assert r["arm"]==arm and r["failure_count"]==0 and not r["native_art_accepted"] and r["no_launch_claim"]
    assert r["actual_renderer"]=="forward_plus" and r["actual_driver"]=="vulkan" and r["actual_display"]=="X11" and r["actual_adapter"] and r["requested_cpu_index"]>=0
    assert r["actual_settings"]=={"quality":2,"contact_shadows":False,"outdoor_atmosphere":0}
    assert r["source_manifest_sha256"]==source and r["source_reference_sha256"]==photo and r["saved_before"]==r["saved_after"]
    assert [q["site"] for q in r["rows"]]==list(site_names)
    for row in r["rows"]:
        geom=row["geometry"];positive=arm=="positive"
        assert row["placement"]["ok"] and geom["source_active"]==positive and geom["active"]<=10 and geom["cache"]<=6
        assert abs(geom["ray"]["height"]-geom["height"])<.035 and abs(row["placement"]["ground_y"]-geom["height"])<.035
        assert len(geom["mesh_rows"])==1
        assert geom["mesh_rows"][0]["vertices"]==(6561 if positive else 289) and geom["mesh_rows"][0]["indices"]==(38400 if positive else 1536)
        for k in ("real_ready","fixed_inspection"):
            f=row[k];name=f["name"];p=folder/(name+".png")
            assert read(folder/(name+".json"))==f and sha(p)==f["actual_full_frame_sha256"] and f["draw_frames"]==16 and f["actual_camera_current"]
            assert f["source_reference"]["photo_sha256"]==photo and f["source_reference"]["is_reference_not_albedo"]
            assert f["framebuffer"]==[960,540] and f["logical"]==[1600.0,900.0]
            im=Image.open(p);im.load();assert im.size==(960,540)
            frames[(arm,row["site"],k)]=(f,np.asarray(im.convert("RGB"),dtype=np.int16))
assert reports["stock"]["environment"]==reports["positive"]["environment"]==reports["negative"]["environment"]
assert len({r["actual_adapter"] for r in reports.values()})==1 and len({r["requested_cpu_index"] for r in reports.values()})==1
metrics=[]
for i,site in enumerate(site_names):
    a,b,c=(reports[arm]["rows"][i] for arm in arms)
    assert a["site"]==b["site"]==c["site"] and a["source_point"]==b["source_point"]==c["source_point"]
    assert a["geometry"]==c["geometry"] and a["placement"]==c["placement"]
    assert a["geometry"]["base"]==b["geometry"]["base"] and a["geometry"]["material"]==b["geometry"]["material"] and a["geometry"]["surface_kind"]==b["geometry"]["surface_kind"]
    assert abs(a["geometry"]["height"]-b["geometry"]["height"])>1.0
    for role in ("real_ready","fixed_inspection"):
        f0,i0=frames["stock",site,role];f1,i1=frames["positive",site,role];f2,i2=frames["negative",site,role]
        assert f0==f2 and np.array_equal(i0,i2),(site,role,"stock/negative actual native difference")
        assert f0["source_reference"]==f1["source_reference"]
        if role=="fixed_inspection":
            for k in ("pose","projection_sha256","fov","near","far","attributes","logical","framebuffer"):
                assert f0[k]==f1[k],(site,k,"fixed pose/projection/light mismatch")
            assert f0["camera_role"].startswith("QA matched") and f1["camera_role"].startswith("QA matched")
        d=np.abs(i0-i1);changed=np.any(d>0,axis=2)
        if role=="fixed_inspection":assert changed.any(),(site,"no actual raster source delta")
        metrics.append({"site":site,"role":role,"pixel_count":int(changed.size),"changed_pixels":int(changed.sum()),"mean_abs_rgb":float(d.mean()),"max_abs_rgb":int(d.max()),"actual_source_height_delta_m":b["geometry"]["height"]-a["geometry"]["height"],"geometry_mesh_triangles_stock":a["geometry"]["mesh_rows"][0]["indices"]//3,"geometry_mesh_triangles_positive":b["geometry"]["mesh_rows"][0]["indices"]//3})
print(json.dumps({"actual_native_pngs":len(frames),"actual_fixed_views":4*3,"real_ready_views":4*3,"actual_adapter":reports["stock"]["actual_adapter"],"no_art_acceptance":True,"no_physical_gpu_or_fps_claim":True,"metrics":metrics},indent=2))
print("SWISS_COMPLETE_NATIVE_MATCHED_SOURCE_VIEWS GREEN (technical proof only)")
