#!/usr/bin/env python3
"""Actual six-arm matched source and lighting comparison. Visual acceptance HOLD."""
import argparse,hashlib,json,pathlib,re,struct,sys
from PIL import Image,ImageChops
p=argparse.ArgumentParser();p.add_argument("evidence",type=pathlib.Path);root=p.parse_args().evidence
arms=("stock","crag-photo","surface","lighting","all","negative")
names=("02-west-ridge","04-southwestern-talus","06-southwest-rock-snowline","03-bergwinkel-valley","04-north-forest-valley","05-near-ground-contact")
keys=([1,9],[3,14])
selected=(root/"vulkan-selected.txt").read_text();sel=re.search(r"(?m)^GPU_INDEX=(\d+)$",selected);assert sel
vulkan=(root/"vulkan-selected-device.log").read_text();gpu=None
for m in re.finditer(r"(?ms)^\s*GPU(\d+):[ \t]*\n(.*?)(?=^\s*GPU\d+:|\Z)",vulkan):
    if m.group(1)==sel.group(1):
        block=m.group(2);assert re.search(r"deviceType\s*=\s*PHYSICAL_DEVICE_TYPE_CPU\b",block)
        name=re.search(r"(?m)^\s*deviceName\s*=\s*(.+?)\s*$",block);assert name;gpu=name.group(1).strip();break
assert gpu and any(x in gpu.lower() for x in ("llvmpipe","lavapipe"))
sha=lambda b:hashlib.sha256(b).hexdigest()
raw={};images={}
for arm in arms:
    folder=root/arm;q=json.loads((folder/"report.json").read_text());raw[arm]=q
    cp=arm in ("crag-photo","surface","lighting","all");detail=arm in ("surface","all");light=arm in ("lighting","all")
    assert q["suite"]=="source-crag-photo-surface-light-composition" and q["arm"]==arm and q["no_launch_no_score"] and q["actual_native_inspection_only"]
    assert q["renderer"]=="forward_plus" and q["render_driver"]=="vulkan" and q["draw_frames_each"]==32 and q["adapter"].strip().lower()==gpu.lower() and q["requested_cpu_index"]==int(sel.group(1))
    assert [r["name"] for r in q["rows"]]==list(names)
    assert q["coarse_all_tiles"]["triangles"]==(455680 if cp else 311296)
    assert q["coarse_all_tiles"]["stride_counts"]==({"2":48,"4":208} if cp else {"4":256})
    m=q["material"];assert m["photo_active"]==cp and m["surface_active"]==detail and m["shader"]==("res://shaders/swiss_geospatial_detail.gdshader" if detail else "res://shaders/swiss_geospatial.gdshader")
    if cp:assert m["actual_bound_textures"]["swiss_photo_macro"]["sha256"]=="3777fef1380e6d4a1aa552cea9ff674b9a65e39db4f9719cb73b5037d1c4dd67"
    if detail:
        for k,r in m["actual_bound_textures"].items():
            if k.startswith(("swiss_weathered","swiss_layered")):assert r["sha256"]==q["source_hashes"][r["path"]]
        assert sum(k.startswith(("swiss_weathered","swiss_layered")) for k in m["actual_bound_textures"])==5
    e=q["environment"];assert e["surveyed_meta"]==light and e["ssao"]==light and e["ssil"]==light and e["volume"]==light
    log=(folder/"godot.log").read_text(errors="replace")
    dev=re.search(r"(?m)^Vulkan [^\n]*? - Forward\+ - Using Device #(\d+): [^\n]*? - (.+?)\s*$",log)
    assert dev and dev.group(1)==sel.group(1) and dev.group(2).strip().lower()==gpu.lower()
    assert not re.search(r"(?im)script error:|shader (?:compilation|compile|parser|parse) (?:failed|error)|shader error|error:.*(?:invalid shader|shader compilation|shader parser|compiling shader|shader_rd\.cpp)",log)
    for i,r in enumerate(q["rows"]):
        name=r["name"];path=folder/(name+".png");b=path.read_bytes()
        assert b[:8]==b"\x89PNG\r\n\x1a\n" and struct.unpack(">II",b[16:24])==(960,540) and (r["width"],r["height"])==(960,540) and sha(b)==r["sha256"]
        with Image.open(path) as im:im.verify()
        with Image.open(path) as im:im.load();images[arm,name]=im.convert("RGB")
        t=r["terrain_tile_witness"];assert t["actual_runtime_max_post_error_m"]<.0001 and t["unmodified_source_max_post_error_m"]<.0001 and r["photo_source_reference"]["not_albedo"]
        assert r["is_crag"]==(i<2)
        if i<2:
            assert t["key"]==keys[i] and t["visible"] and not t["physical_near"] and t["authored_pond_modified_emitted_vertices"]==0 and t["stride"]==(2 if cp else 4)
            assert r["physical_collision"]==q["initial_collision"] and r["fine_keys"]==q["initial_fine_keys"]
s,cp,detail,light,full,n=(raw[a] for a in arms)
for k in ("source_hashes","initial_collision","initial_fine_keys"):assert all(q[k]==s[k] for q in raw.values()),k
assert s["material"]==n["material"];assert cp["material"]==light["material"];assert detail["material"]==full["material"]
assert s["environment"]==n["environment"]==cp["environment"]==detail["environment"]
assert light["environment"]==full["environment"] and light["environment"]!=cp["environment"]
assert s["coarse_all_tiles"]==n["coarse_all_tiles"] and cp["coarse_all_tiles"]==detail["coarse_all_tiles"]==light["coarse_all_tiles"]==full["coarse_all_tiles"]
assert s["coarse_all_tiles"]["sha256"]!=cp["coarse_all_tiles"]["sha256"]
pose=("name","is_crag","source_xz_m","ground_world","terrain_altitude_m","eye_world","target_world","camera_forward","physical_vertical_fov_deg","physical_focal_mm","focus_m","frustum_near","frustum_far","manual_ev100","width","height","photo_source_reference","physical_collision","fine_keys")
def deltas(a,b,name):
    d=ImageChops.difference(images[a,name],images[b,name])
    vals=list(d.getdata());center=list(d.crop((320,160,640,380)).getdata())
    return {"whole_fraction_ge8":sum(max(v)>=8 for v in vals)/len(vals),"center_fraction_ge8":sum(max(v)>=8 for v in center)/len(center),"center_mean_abs_rgb":sum(sum(v) for v in center)/(3*len(center))}
comparisons=[]
for i,name in enumerate(names):
    r={a:raw[a]["rows"][i] for a in arms}
    assert all(all(x[k]==r["stock"][k] for k in pose) for x in r.values()),(name,"mixed camera/source/collision")
    assert r["stock"]["terrain_tile_witness"]==r["negative"]["terrain_tile_witness"]
    assert r["crag-photo"]["terrain_tile_witness"]==r["surface"]["terrain_tile_witness"]==r["lighting"]["terrain_tile_witness"]==r["all"]["terrain_tile_witness"]
    neg=deltas("stock","negative",name)
    vals={k:deltas(a,b,name) for k,a,b in (("cp","stock","crag-photo"),("surface","crag-photo","surface"),("lighting","crag-photo","lighting"),("surface_under_lighting","lighting","all"),("lighting_under_surface","surface","all"),("all","stock","all"))}
    def effect(v):return v["center_fraction_ge8"]>neg["center_fraction_ge8"]+.02 and v["center_mean_abs_rgb"]>neg["center_mean_abs_rgb"]+.5
    comparisons.append({"name":name,"negative_drift":neg,"deltas":vals,"effects":{k:effect(v) for k,v in vals.items()},"hashes":{a:x["sha256"] for a,x in r.items()}})
# Predeclared material views require actual independent visible material
# changes, plus actual lighting effect in valley and combined control.
crag=any(x["effects"]["cp"] for x in comparisons[:2])
material=any(x["effects"]["surface"] and x["effects"]["surface_under_lighting"] for x in comparisons if x["name"] in ("06-southwest-rock-snowline","05-near-ground-contact"))
lighting=any(x["effects"]["lighting"] and x["effects"]["lighting_under_surface"] for x in comparisons if x["name"] in ("03-bergwinkel-valley","04-north-forest-valley"))
review={"scope":"actual six-arm source/renderer matched fixed inspections only; no appearance, gameplay or physical GPU acceptance","adapter":gpu,"device_index":int(sel.group(1)),"actual_source_geometry_collision_and_camera_match":True,"crag_effect":crag,"near_mid_surface_effect":material,"valley_lighting_effect":lighting,"visual_acceptance":False,"comparisons":comparisons}
(root/"swiss-source-light-review.json").write_text(json.dumps(review,indent=2)+"\n");print(json.dumps(review,indent=2));sys.exit(0 if crag and material and lighting else 1)
