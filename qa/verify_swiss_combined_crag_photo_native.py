#!/usr/bin/env python3
"""Actual matched native source-only inspections, no aesthetic acceptance."""
import argparse,hashlib,json,pathlib,re,struct,statistics,sys
from PIL import Image,ImageChops
p=argparse.ArgumentParser()
p.add_argument("evidence",type=pathlib.Path)
a=p.parse_args();root=a.evidence
arms=("stock","combined","negative")
names=("02-west-ridge","04-southwestern-talus","03-bergwinkel-valley","04-north-forest-valley","05-near-ground-contact")
crag_keys=([1,9],[3,14])
selected=(root/"vulkan-selected.txt").read_text();sel=re.search(r"(?m)^GPU_INDEX=(\d+)$",selected);assert sel
vulkan=(root/"vulkan-selected-device.log").read_text();gpu=None
for m in re.finditer(r"(?ms)^\s*GPU(\d+):[ \t]*\n(.*?)(?=^\s*GPU\d+:|\Z)",vulkan):
    if m.group(1)==sel.group(1):
        block=m.group(2);assert re.search(r"deviceType\s*=\s*PHYSICAL_DEVICE_TYPE_CPU\b",block)
        name=re.search(r"(?m)^\s*deviceName\s*=\s*(.+?)\s*$",block);assert name;gpu=name.group(1).strip();break
assert gpu and any(x in gpu.lower() for x in ("llvmpipe","lavapipe"))
sha=lambda b:hashlib.sha256(b).hexdigest()
raw={};images={}
report={"scope":"actual matched Swiss native software Vulkan source inspection (not gameplay, aesthetic approval or hardware performance)","actual_cpu_gpu_index":int(sel.group(1)),"actual_cpu_gpu_name":gpu,"visual_acceptance":False,"comparisons":[]}
for arm in arms:
    folder=root/arm;q=json.loads((folder/"report.json").read_text());raw[arm]=q
    candidate=arm=="combined"
    assert q["suite"]=="combined-crag-photo" and q["arm"]==arm and q["actual_native_inspection_only"] and q["no_launch_no_score"]
    assert q["renderer"]=="forward_plus" and q["render_driver"]=="vulkan" and q["draw_frames_each"]==16 and q["adapter"].strip().lower()==gpu.lower() and q["requested_cpu_index"]==int(sel.group(1))
    assert [v["name"] for v in q["rows"]]==list(names)
    assert q["coarse_all_tiles"]["triangles"]==(455680 if candidate else 311296)
    assert q["coarse_all_tiles"]["stride_counts"]==({"2":48,"4":208} if candidate else {"4":256})
    assert q["material"]["photo_active"]==candidate and not q["material"]["surface_active"] and q["material"]["shader"]=="res://shaders/swiss_geospatial.gdshader"
    if candidate:assert q["material"]["actual_bound_textures"]["swiss_photo_macro"]["sha256"]=="3777fef1380e6d4a1aa552cea9ff674b9a65e39db4f9719cb73b5037d1c4dd67"
    log=(folder/"godot.log").read_text(errors="replace")
    device=re.search(r"(?m)^Vulkan [^\n]*? - Forward\+ - Using Device #(\d+): [^\n]*? - (.+?)\s*$",log)
    assert device and device.group(1)==sel.group(1) and device.group(2).strip().lower()==gpu.lower(),(arm,"actual Vulkan index/name mismatch")
    assert not re.search(r"(?im)script error:|shader (?:compilation|compile|parser|parse) (?:failed|error)|shader error|error:.*(?:invalid shader|shader compilation|shader parser|compiling shader|shader_rd\.cpp)",log)
    for i,v in enumerate(q["rows"]):
        name=v["name"];path=folder/(name+".png");b=path.read_bytes()
        assert b[:8]==b"\x89PNG\r\n\x1a\n" and struct.unpack(">II",b[16:24])==(960,540) and (v["width"],v["height"])==(960,540) and sha(b)==v["sha256"]
        with Image.open(path) as im:im.verify()
        with Image.open(path) as im:im.load();images[arm,name]=im.convert("RGB")
        t=v["terrain_tile_witness"];assert t["actual_runtime_max_post_error_m"]<.0001 and t["unmodified_source_max_post_error_m"]<.0001 and v["photo_source_reference"]["not_albedo"]
        assert v["is_crag"]==(i<2)
        if i<2:
            assert t["key"]==crag_keys[i] and t["visible"] and not t["physical_near"] and t["authored_pond_modified_emitted_vertices"]==0 and t["stride"]==(2 if candidate else 4)
            assert v["physical_collision"]==q["initial_collision"] and v["fine_keys"]==q["initial_fine_keys"]
stock,combined,negative=(raw[x] for x in arms)
for k in ("environment","source_hashes","initial_collision","initial_fine_keys"):
    assert stock[k]==combined[k]==negative[k],k
assert stock["material"]==negative["material"] and stock["coarse_all_tiles"]==negative["coarse_all_tiles"]
assert stock["coarse_all_tiles"]["sha256"]!=combined["coarse_all_tiles"]["sha256"]
pose_keys=("name","is_crag","source_xz_m","ground_world","terrain_altitude_m","eye_world","target_world","camera_forward","physical_vertical_fov_deg","physical_focal_mm","focus_m","frustum_near","frustum_far","manual_ev100","width","height","photo_source_reference","physical_collision","fine_keys")
def deltas(x,y):
    image=ImageChops.difference(x,y)
    vals=list(image.getdata());center=list(image.crop((320,160,640,380)).getdata())
    return {"whole_fraction_ge8":sum(max(v)>=8 for v in vals)/len(vals),"center_fraction_ge8":sum(max(v)>=8 for v in center)/len(center),"center_mean_abs_rgb":sum(sum(v) for v in center)/(3*len(center))}
for i,(x,y,z) in enumerate(zip(stock["rows"],combined["rows"],negative["rows"])):
    assert all(x[k]==y[k]==z[k] for k in pose_keys),(x["name"],"unmatched source/physical/camera")
    assert x["terrain_tile_witness"]==z["terrain_tile_witness"],(x["name"],"negative source geometry differs")
    if i<2:assert x["terrain_tile_witness"]["geometry_sha256"]!=y["terrain_tile_witness"]["geometry_sha256"] and y["terrain_tile_witness"]["triangles"]>x["terrain_tile_witness"]["triangles"]
    b=images["stock",x["name"]];c=images["combined",x["name"]];n=images["negative",x["name"]]
    bn=deltas(b,n);bc=deltas(b,c);nc=deltas(n,c)
    visible=min(bc["center_fraction_ge8"],nc["center_fraction_ge8"])>bn["center_fraction_ge8"] and min(bc["center_mean_abs_rgb"],nc["center_mean_abs_rgb"])>bn["center_mean_abs_rgb"]
    report["comparisons"].append({"name":x["name"],"is_crag":i<2,"same_exact_native_pose_and_physical_source":True,"hashes":{arm:row["sha256"] for arm,row in zip(arms,(x,y,z))},"stock_negative_temporal_control":bn,"stock_combined":bc,"negative_combined":nc,"positive_center_effect_exceeds_negative_drift":visible})
report["all_source_physical_camera_match"]=True
report["at_least_one_actual_crag_effect_beyond_drift"]=any(x["is_crag"] and x["positive_center_effect_exceeds_negative_drift"] for x in report["comparisons"])
report["at_least_one_actual_material_pose_effect_beyond_drift"]=any(not x["is_crag"] and x["positive_center_effect_exceeds_negative_drift"] for x in report["comparisons"])
report["hold_reason"]="No photorealism or native GPU acceptance. Must review all actual images and the prior independent source views. No performance threshold is inferred from software renderer."
(root/"swiss-combined-native-review.json").write_text(json.dumps(report,indent=2)+"\n")
print(json.dumps(report,indent=2));sys.exit(0 if report["at_least_one_actual_crag_effect_beyond_drift"] and report["at_least_one_actual_material_pose_effect_beyond_drift"] else 1)
