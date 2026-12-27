#!/usr/bin/env python3
"""Verify independent real film source staged-once actual physical crate impact.
No post-release body/contact/score injection; both arms use same camera and lens.
"""
import json,argparse,math,hashlib
from pathlib import Path
from PIL import Image
ap=argparse.ArgumentParser()
ap.add_argument("--baseline",required=True);ap.add_argument("--candidate",required=True);ap.add_argument("--out",required=True);a=ap.parse_args()
p1,p2=Path(a.baseline),Path(a.candidate)
b=json.loads((p1/"take.json").read_text());c=json.loads((p2/"take.json").read_text())
assert b["initial"]==c["initial"] and b["source_sha"]==c["source_sha"]
assert b["actual_contact_staged_once"] and c["actual_contact_staged_once"] and b["texture_only"] and c["texture_only"] and not b["material_shards"] and c["material_shards"]
assert b["renderer"]==c["renderer"] and b["fps"]==c["fps"]==30
assert len(b["rows"])==len(c["rows"])==60
peak=[0.]*5; old=[];new=[]; rigid_max=0; draw_delta=[]; primitive_delta=[]
for x,y in zip(b["rows"],c["rows"]):
 assert all(x[k]==y[k] for k in ("frame","score","state","hits","target_hit","simulation_s")),(x["frame"],x,y)
 diff=[math.dist(x[k],y[k]) for k in ("tire","velocity","spin","camera","camera_direction")]
 peak=[max(a,b) for a,b in zip(peak,diff)]
 assert len(x["fragments"])==len(y["fragments"]),(x["frame"],len(x["fragments"]),len(y["fragments"]))
 for xf,yf in zip(x["fragments"],y["fragments"]):
  assert math.dist(xf["position"],yf["position"])<.001 and math.dist(xf["velocity"],yf["velocity"])<.001
 rigid_max=max(rigid_max,len(y["fragments"]))
 old+=x["actual_decorative_chips"];new+=y["actual_decorative_chips"]
 for root,row in [(p1,x),(p2,y)]:
  path=root/("frame_%04d.png"%row["frame"])
  assert hashlib.sha256(path.read_bytes()).hexdigest()==row["sha256"]
  with Image.open(path) as im:assert im.size==(1280,720)
 draw_delta.append(y["draws"]-x["draws"]);primitive_delta.append(y["primitives"]-x["primitives"])
assert max(peak)<=.001,peak
assert c["rows"][-1]["target_hit"] and rigid_max>0 and old and new
assert all(x["type"]=="QuadMesh" and x["texture_only"] and "medium_shards" not in x for x in old),old[:1]
assert all(x.get("medium_shards",{}).get("count",0)>0 for x in new),new[:1]
assert old[0]["actual_particle_count"]==new[0]["actual_particle_count"]+new[0]["medium_shards"]["count"]
medium=[s for row in c["rows"] for s in row["actual_medium_shards"]]
wood=[s for s in medium if s["kind"]==0 and not s["rolling_contact"]]
soil=[s for s in medium if s["kind"]==4 and s["rolling_contact"]]
assert wood and soil and len(wood)+len(soil)==len(medium)
assert all(s["source_impulse_ns"]>0 for s in soil)
assert not any(row["actual_medium_shards"] for row in b["rows"])
assert max(s["actual_visible"] for s in wood)>=5 and max(s["actual_tumbled"] for s in wood)>=5
assert all(.015<=s["min_extent_m"]<s["max_extent_m"]<=.20 and s["physical_colliders"]==0 and s["visual_only"] for s in medium)
assert all(m["actual_mesh"]=="ArrayMesh" and m["vertices"]>=60 and m["vertices"]==m["normals"]==m["uv"] and m["texture"].endswith("farm_wood_albedo.jpg" if s["kind"]==0 else "grass_path_2_albedo.jpg") and not m["emission"] and m["shadow"]==0 for s in medium for m in s["actual_meshes"])
assert len({tuple(t["basis_x"]) for s in medium for m in s["actual_meshes"] for t in m["instances"]})>8
assert all(x["type"]=="QuadMesh" and x["texture_only"] and not x["shadow_casting"] and x["actual_max_extent_m"]<.11 and x["actual_particle_count"]<=90 and x["source_atlas"].endswith("contact_chips.png") for x in new),new[:1]
assert c["rows"][-1]["score"]==b["rows"][-1]["score"]
out={"renderer":c["renderer"],"source_sha":c["source_sha"],"actual_staged_initial":c["initial"],"physical_max_position_delta":peak[0],"physical_max_velocity_delta":peak[1],"physical_max_spin_delta":peak[2],"max_camera_position_delta":peak[3],"max_camera_direction_delta":peak[4],"actual_same_rigid_fragment_peak":rigid_max,"actual_old_mesh":old[0],"actual_new_sprite":new[0],"actual_medium_shard_peak":max(s["actual_visible"] for s in wood),"actual_tumbled_peak":max(s["actual_tumbled"] for s in wood),"actual_substantial_mesh_sample":wood[-1],"actual_soil_contact_samples":len(soil),"score":c["rows"][-1]["score"],"frames":60,"native_draw_delta_range":[min(draw_delta),max(draw_delta)],"primitive_delta_range":[min(primitive_delta),max(primitive_delta)],"visual_review_required":True}
Path(a.out).write_text(json.dumps(out,indent=2));print(json.dumps(out))
