#!/usr/bin/env python3
"""Actual native fixed source ice-view validation, no appearance approval."""
import argparse,hashlib,json,pathlib,re,struct,sys,math
from PIL import Image,ImageChops
p=argparse.ArgumentParser();p.add_argument("evidence",type=pathlib.Path);args=p.parse_args();root=args.evidence
arms=("stock","positive","negative")
selected=(root/"vulkan-selected.txt").read_text();sel=re.search(r"(?m)^GPU_INDEX=(\d+)$",selected);assert sel
vulkan=(root/"vulkan-selected-device.log").read_text();gpu=None
for m in re.finditer(r"(?ms)^\s*GPU(\d+):[ \t]*\n(.*?)(?=^\s*GPU\d+:|\Z)",vulkan):
    if m.group(1)==sel.group(1):
        block=m.group(2);assert re.search(r"deviceType\s*=\s*PHYSICAL_DEVICE_TYPE_CPU\b",block)
        name=re.search(r"(?m)^\s*deviceName\s*=\s*(.+?)\s*$",block);assert name;gpu=name.group(1).strip();break
assert gpu and any(x in gpu.lower() for x in ("llvmpipe","lavapipe"))
sha=lambda b:hashlib.sha256(b).hexdigest()
raw={};images={}
source_maps={"albedo_sha":"9aa010f0fa4e01a982e593eb5b06f82671acc9023a67d9451bbc94cacd7ef44c","normal_sha":"f2c190e341fede5bec99c86757529e4df387dba8a1ab8127bcc85b7ed528a018","roughness_sha":"52a806348c7ddb23f201e4c1fc677e33914f0921ba7253163533daee3c4de121"}
for arm in arms:
    folder=root/arm;q=json.loads((folder/"report.json").read_text());raw[arm]=q
    assert q["arm"]==arm and q["actual_native_fixed_camera_inspection"] and q["no_launch_no_score"] and not q["visual_acceptance"]
    assert q["renderer"]=="forward_plus" and q["driver"]=="vulkan" and q["adapter"].strip().lower()==gpu.lower() and q["selected_cpu_index"]==int(sel.group(1))
    s=q["source"];assert s["id"]=="EVEREST-TARGET-0427" and s["category"]=="ice" and s["score"]==400 and s["frozen"] and s["layer"]==2 and s["mask"]==5
    assert abs(s["mass"]-115.21792602539063)<.00001
    if arm=="positive":
        assert s["shape"]=="ConvexPolygonShape3D" and s["source_proxy"]=="rock_07" and s["actual_hull_points"]>=4
        assert all(s["actual_material"][k]==x for k,x in source_maps.items())
    else:assert s["shape"]=="SphereShape3D" and s["mesh"]=="SphereMesh" and not s["source_proxy"]
    log=(folder/"godot.log").read_text(errors="replace")
    dev=re.search(r"(?m)^Vulkan [^\n]*? - Forward\+ - Using Device #(\d+): [^\n]*? - (.+?)\s*$",log)
    assert dev and dev.group(1)==sel.group(1) and dev.group(2).strip().lower()==gpu.lower()
    assert not re.search(r"(?im)script error:|shader (?:compilation|compile|parser|parse) (?:failed|error)|shader error|error:.*(?:invalid shader|shader compilation|shader parser|compiling shader|shader_rd\.cpp)",log)
    assert len(q["rows"])==3
    for i,r in enumerate(q["rows"]):
        name=f"ice-parked-{i:02}.png";assert r["name"]==name and r["actual_framebuffer"]==[960,540]
        path=folder/name;b=path.read_bytes();assert b[:8]==b"\x89PNG\r\n\x1a\n" and struct.unpack(">II",b[16:24])==(960,540) and sha(b)==r["sha256"]
        with Image.open(path) as im:im.verify()
        with Image.open(path) as im:im.load();images[arm,i]=im.convert("RGB")
        lo,hi=r["subject_uv_min"],r["subject_uv_max"];assert all(0<=x<=1 for x in lo+hi) and hi[1]-lo[1]>.10
s,p,n=(raw[a] for a in arms)
assert s["source"]==n["source"]
for k in ("terrain","lighting"):
    assert s[k]==p[k]==n[k]
keys=("id","site","ground","mass","category","score","frozen","layer","mask","prior_radius","dem_sha256")
assert all(s["source"][k]==p["source"][k] for k in keys)
assert s["source"]["body_position"][::2]==p["source"]["body_position"][::2]
pose=("name","eye","aim","camera_forward","fov","focal_mm","viewport","actual_framebuffer")
rows=[]
for i,(a,b,c) in enumerate(zip(s["rows"],p["rows"],n["rows"])):
    assert all(a[k]==b[k]==c[k] for k in pose)
    assert a["subject_uv_min"]==c["subject_uv_min"] and a["subject_uv_max"]==c["subject_uv_max"]
    lo=[min(a["subject_uv_min"][j],b["subject_uv_min"][j]) for j in range(2)]
    hi=[max(a["subject_uv_max"][j],b["subject_uv_max"][j]) for j in range(2)]
    roi=(max(0,math.floor(lo[0]*960)-4),max(0,math.floor(lo[1]*540)-4),min(960,math.ceil(hi[0]*960)+4),min(540,math.ceil(hi[1]*540)+4))
    def diff(x,y):
        d=list(ImageChops.difference(images[x,i],images[y,i]).crop(roi).getdata())
        return {"fraction_ge8":sum(max(v)>=8 for v in d)/len(d),"mean_abs_rgb":sum(sum(v) for v in d)/(3*len(d))}
    neg,sp,np=diff("stock","negative"),diff("stock","positive"),diff("negative","positive")
    effect=min(sp["fraction_ge8"],np["fraction_ge8"])>neg["fraction_ge8"]+.10 and min(sp["mean_abs_rgb"],np["mean_abs_rgb"])>neg["mean_abs_rgb"]+1.0
    rows.append({"name":a["name"],"actual_projected_source_union_roi":roi,"negative_drift":neg,"stock_positive":sp,"negative_positive":np,"effect":effect,"hashes":{arm:r["sha256"] for arm,r in zip(arms,(a,b,c))}})
report={"scope":"actual parked authored source target fixed QA camera; not gameplay capture, GPU performance or scenery aesthetic acceptance", "actual_source_geometry_and_terrain_lighting_pose_match":True,"adapter":gpu,"device_index":int(sel.group(1)),"actual_effect_beyond_drift":sum(r["effect"] for r in rows)>=2,"visual_acceptance":False,"rows":rows}
(root/"ice-native-review.json").write_text(json.dumps(report,indent=2)+"\n");print(json.dumps(report,indent=2));sys.exit(0 if report["actual_effect_beyond_drift"] else 1)
