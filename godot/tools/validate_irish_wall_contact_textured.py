import argparse,json,math,hashlib
from pathlib import Path
from PIL import Image
a=argparse.ArgumentParser();a.add_argument("--baseline",required=True);a.add_argument("--candidate",required=True);a.add_argument("--out",required=True);a=a.parse_args()
p1,p2=Path(a.baseline),Path(a.candidate);b=json.loads((p1/"frame-samples.json").read_text());c=json.loads((p2/"frame-samples.json").read_text())
assert b["legal_normal_launch"] and c["legal_normal_launch"] and not b["texture_only"] and c["texture_only"]
assert b["actual_contact"]==c["actual_contact"] and c["actual_contact"]["actual_impulse_ns"]>100
assert b["actual_source"]==c["actual_source"] and len(b["rows"])==len(c["rows"])==90
old=[];new=[];peak=[0.]*4
for x,y in zip(b["rows"],c["rows"]):
 assert all(x[k]==y[k] for k in ("frame","actual_game_time_s","actual_score","actual_state","actual_orbit_active"))
 dp=[math.dist(x[k],y[k]) for k in ("actual_body_xyz","actual_velocity_mps","actual_camera_xyz","actual_camera_basis_z")]
 peak=[max(a,b) for a,b in zip(peak,dp)]
 old+=x["actual_rubber_sprites"];new+=y["actual_rubber_sprites"]
 for p,r in [(p1,x),(p2,y)]:
  with Image.open(p/"frames"/("frame_%04d.png"%r["frame"])) as im:assert im.size==(1280,720)
assert max(peak)<.002,peak
assert old and new and all(x["type"]=="ArrayMesh" for x in old)
assert all(x["type"]=="QuadMesh" and x["shadow"]==0 and x["shader"].endswith("impact_contact_sprite.gdshader") and x["max_extent_m"]<.12 for x in new)
out={"actual_legal_source_wall_contact":c["actual_contact"],"actual_source_same":True,"physical_camera_max_deltas":peak,"old_mesh":old[0],"new_sprite":new[0],"frames":90}
Path(a.out).write_text(json.dumps(out,indent=2));print(json.dumps(out))
