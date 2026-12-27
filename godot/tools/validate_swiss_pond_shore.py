"""Actual independent solver route A/B, not a synthetic particle fixture."""
import argparse,hashlib,json,math
from pathlib import Path
from PIL import Image
ap=argparse.ArgumentParser()
ap.add_argument("--baseline",required=True);ap.add_argument("--candidate",required=True);ap.add_argument("--out",required=True);ap.add_argument("--native",action="store_true");a=ap.parse_args()
p1,p2=Path(a.baseline),Path(a.candidate);b=json.loads((p1/"actual-route.json").read_text());c=json.loads((p2/"actual-route.json").read_text())
assert b["role"]==c["role"] and b["launch"]==c["launch"] and b["launch"]["read_only"] and b["launch"]["actual_legal_placement"]
assert b["trigger_tick"]==c["trigger_tick"] and b["trigger_tick"]>0 and b["mud_tick"]==c["mud_tick"]
assert len(b["physics"])==len(c["physics"]) and len(c["physics"])>20
peak=[0.,0.,0.,0.,0.]
for x,y in zip(b["physics"],c["physics"]):
 assert all(x[k]==y[k] for k in ("tick","score","contact","surface","water_entries")),(x["tick"],x,y)
 diff=[math.dist(x[k],y[k]) for k in ("position","velocity","angular")]+[abs(x["impulse"]-y["impulse"]),abs(x["heat"]-y["heat"])]
 peak=[max(a,b) for a,b in zip(peak,diff)]
assert max(peak[:3])<=.001 and peak[4]<=.00001,"new visual-only path changed actual physical trajectory or thermal state"
assert b["observations"]==c["observations"],"actual surface event observer changed"
f=c["fx"];role=c["role"]
if role in ("grass","dirt"):
 t=f["rolling_texture"]
 assert t["positive_solver_ticks"]>0 and t["emitted_dust"]>0 and t["physical_colliders"]==0 and t["visual_only"]
 if role=="grass":assert t["emitted_grass_blades"]>0
 if role=="dirt":assert t["emitted_dry_grains"]>0
elif role in ("snow","everest"):
 assert f["snow"]["powder_contacts"]>0 and f["snow_texture"]["enabled"] and f["snow_texture"]["physical_colliders"]==0
elif role=="water":
 assert f["water_entries"]>0
 if c["mud_tick"]>0:assert f["rolling_texture"]["emitted_wet_mud"]>0
elif role=="lava":
 assert any(row["heat"]>0 for row in c["physics"]) and f["lava_texture"]["verified_solver_contact_splashes"]>0 and f["lava_texture"]["physical_colliders"]==0
frames=[]
assert b["fx"]["source_pond_visual"]["enabled"] and c["fx"]["source_pond_visual"]["enabled"]
assert not b["fx"]["source_pond_visual"]["soft_source_shore"] and c["fx"]["source_pond_visual"]["soft_source_shore"]
assert c["fx"]["source_pond_visual"]["physical_colliders_added"]==0
if a.native:
 assert len(b["frames"])==len(c["frames"])>=2
 for x,y in zip(b["frames"],c["frames"]):
  assert x["tick"]==y["tick"] and x["role"]==y["role"] and x["camera"]==y["camera"]
  xpond=x["fx"]["source_pond_visual"];ypond=y["fx"]["source_pond_visual"]
  assert xpond["actual_entry_records"]==ypond["actual_entry_records"] and ypond["physical_colliders_added"]==0
  assert xpond["physical_light_units"]==ypond["physical_light_units"]
  if c["renderer"]=="gl_compatibility":assert not ypond["physical_light_units"]
  assert len(xpond["actual_visual_materials"])==len(ypond["actual_visual_materials"])>0
  for prev,next in zip(xpond["actual_visual_materials"],ypond["actual_visual_materials"]):
   assert all(prev[k]==next[k] for k in ("bed_sha256","bed_size","center","radii","level"))
   assert next["shader"]==prev["shader"] and "swiss_tarn_source_web" in next["shader"]
   assert prev["shore_field_size"] in ("(0.0, 0.0)","(0, 0)") and str(next["shore_field_size"]).startswith("(128"),(prev,next)
  for root,frame in [(p1,x),(p2,y)]:
   path=root/frame["name"];assert hashlib.sha256(path.read_bytes()).hexdigest()==frame["sha"]
   with Image.open(path) as im:assert im.size==(1280,720)
  frames.append({"tick":x["tick"],"role":x["role"],"baseline_draws":x["draws"],"candidate_draws":y["draws"],"baseline_primitives":x["primitives"],"candidate_primitives":y["primitives"],"camera":y["camera"]})
Path(a.out).write_text(json.dumps({"role":role,"actual_legal_launch":c["launch"],"actual_trigger_tick":c["trigger_tick"],"actual_wet_mud_tick":c["mud_tick"],"physical_max_position_delta":peak[0],"physical_max_velocity_delta":peak[1],"physical_max_angular_delta":peak[2],"max_impulse_delta":peak[3],"max_heat_delta":peak[4],"source_contacts":c["observations"],"actual_candidate_final_fx":f,"actual_native_frames":frames,"visual_acceptance":"Independent human screenshot review required. Projected transparent pixel footprint and draw counts are not GPU timing or measured hardware FPS."},indent=2))
print("Actual independent physical/event surface A/B passed:",role,peak)
