import argparse,json,math,hashlib
from pathlib import Path
from PIL import Image
a=argparse.ArgumentParser();a.add_argument("--baseline",required=True);a.add_argument("--candidate",required=True);a.add_argument("--out",required=True);a=a.parse_args()
p1,p2=Path(a.baseline),Path(a.candidate);b=json.loads((p1/"take.json").read_text());c=json.loads((p2/"take.json").read_text())
assert not b["material_shards"] and c["material_shards"]
assert b["normal_legal_launch"] and c["normal_legal_launch"] and b["launch"]==c["launch"] and b["actual_solver_trigger"]==c["actual_solver_trigger"]
assert b["renderer"]==c["renderer"] and b["fps"]==c["fps"]==30
assert len(b["frames"])==len(c["frames"])==30
peak=[0.]*5;visible=0
for x,y in zip(b["frames"],c["frames"]):
 assert all(x[k]==y[k] for k in ("frame","score","state","contact","water_entries","mode","physical_units"))
 assert x["mode"]==y["mode"]=="SKATE CAM" and x["framed"] and y["framed"]
 assert x["rig"].get("camera_sphere_clear",False) and y["rig"].get("camera_sphere_clear",False)
 if c["renderer"]=="gl_compatibility":assert not y["physical_units"]
 diff=[math.dist(x[k],y[k]) for k in ("tire","velocity","spin","camera","camera_direction")]
 peak=[max(a,b) for a,b in zip(peak,diff)]
 f=y["fx"]["rolling_texture"];visible=max(visible,f["actual_visible"])
 for path,row in [(p1,x),(p2,y)]:
  png=path/("frame_%04d.png"%row["frame"]);assert hashlib.sha256(png.read_bytes()).hexdigest()==row["sha256"]
  with Image.open(png) as im:assert im.size==(1280,720)
assert max(peak)<.002,peak
f=c["actual_final_fx"]["rolling_texture"];assert f["actual_high_contact_pulses"]>0 and f["actual_pulse_grass_blades"]>0 and visible>0
if c["role"]=="water":assert f["actual_pulse_wet_mud"]>0
assert f["actual_medium_shards"]>0 and f["actual_medium_shard_pulses"]>0
assert b["actual_final_fx"]["rolling_texture"]["actual_medium_shards"]==0
medium=[s for row in c["frames"] for s in row["fx"]["actual_medium_live"]]
assert medium and all(s["rolling_contact"] and s["source_impulse_ns"]>0 and s["kind"]==4 and s["physical_colliders"]==0 and s["max_extent_m"]<.07 for s in medium)
assert max(s["actual_visible"] for s in medium)>0
out={"renderer":c["renderer"],"role":c["role"],"actual_source_trigger":c["actual_solver_trigger"],"actual_physical_camera_max_deltas":peak,"actual_peak_visible":visible,"actual_final_fx":f,"contiguous_real_720p30_frames":30,"no_interpolation":True}
Path(a.out).write_text(json.dumps(out,indent=2));print(json.dumps(out))
