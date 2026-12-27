import argparse,json,math,hashlib
from pathlib import Path
from PIL import Image
a=argparse.ArgumentParser();a.add_argument("--baseline",required=True);a.add_argument("--candidate",required=True);a.add_argument("--out",required=True);a=a.parse_args()
p1,p2=Path(a.baseline),Path(a.candidate);b=json.loads((p1/"take.json").read_text());c=json.loads((p2/"take.json").read_text())
assert b["initial"]==c["initial"] and b["actual_contact"]==c["actual_contact"]
assert b["texture_only"] and c["texture_only"] and not b["material_shards"] and c["material_shards"] and b["renderer"]==c["renderer"]
assert c["actual_contact"]["impulse"]>0
old=[];new=[];peak=[0.]*4
assert len(b["rows"])==len(c["rows"])==36
for x,y in zip(b["rows"],c["rows"]):
 assert all(x[k]==y[k] for k in ("frame","score","time","shot","fixed_hits"))
 delta=[math.dist(x[k],y[k]) for k in ("tire","velocity","spin","camera")]
 peak=[max(a,b) for a,b in zip(peak,delta)]
 old+=x["actual_meshes"];new+=y["actual_meshes"]
 for p,row in [(p1,x),(p2,y)]:
  path=p/("frame_%04d.png"%row["frame"]);assert hashlib.sha256(path.read_bytes()).hexdigest()==row["sha256"]
  with Image.open(path) as im:assert im.size==(1280,720)
assert max(peak)<.001 and old and new and c["rows"][-1]["fixed_hits"]>0
assert all(x["type"]=="QuadMesh" for x in old)
medium=[s for row in c["rows"] for s in row["actual_medium_shards"]]
assert not any(row["actual_medium_shards"] for row in b["rows"])
assert medium and {p["kind"] for p in medium}=={2,3} and max(s["actual_visible"] for s in medium)>0 and max(s["actual_tumbled"] for s in medium)>0
assert all(.01<s["min_extent_m"]<s["max_extent_m"]<.15 and s["physical_colliders"]==0 and s["visual_only"] for s in medium)
assert all(x["type"]=="QuadMesh" and x["shadow"]==0 and x["shader"].endswith("impact_contact_sprite"+("_web" if c["renderer"]=="gl_compatibility" else "")+".gdshader") and x["max_extent_m"]<.12 for x in new)
out={"renderer":c["renderer"],"actual_staged_initial":c["initial"],"actual_contact":c["actual_contact"],"physical_max_deltas":peak,"old_mesh":old[0],"new_sprite":new[0],"actual_medium":medium[-1],"medium_visible_peak":max(s["actual_visible"] for s in medium),"score":c["rows"][-1]["score"],"frames":36}
Path(a.out).write_text(json.dumps(out,indent=2));print(json.dumps(out))
