#!/usr/bin/env python3
"""Independent real legal Dingle starter physical/score terminal witness."""
import argparse,json,math
from pathlib import Path
def main():
 ap=argparse.ArgumentParser();ap.add_argument("trace",type=Path);a=ap.parse_args()
 rows=[json.loads(line) for line in a.trace.read_text().splitlines() if line.strip()]
 assert rows[0]["event"]=="session_start" and rows[-1]["event"]=="session_end","incomplete actual trace"
 assert all(r["seq"]==i for i,r in enumerate(rows,1)) and rows[0]["data"]["physics_hz"]==120
 source=[r for r in rows if r["event"]=="irish_dingle_native_source"]
 assert source and source[0]["data"]["source_uuid"]=="3deeb826-8e48-44f9-a5a6-15ef603feb30"
 assert source[0]["data"]["near_sha256"]=="99905f2a68b3a22e38a002968a652e380487ed41576908b82741b392000d2172"
 assert source[0]["data"]["physical_extent_m"]==[320,320]
 launches=[r for r in rows if r["event"]=="launch"]
 results=[]
 for l in launches:
  trial=l["trial"];d=l["data"]
  assert d["stage"]==0 and d["career_mode"]==0 and d["career_tire_id"]=="child_bike" and not d["career_ability_id"]
  setup=[r["data"] for r in rows if r["event"]=="career_launch_loadout" and r["trial"]==trial]
  # Launch-loadout is emitted by the same normal launch immediately before velocity.
  assert setup and all(abs(x["tire_mass_kg"]-.36)<1e-5 for x in setup)
  e=[r["data"] for r in rows if r["event"]=="career_launch_energy" and r["trial"]==trial]
  assert e and e[0]["momentum_ns"]>0
  finishes=[r for r in rows if r["event"]=="run_complete" and r["trial"]==trial and r["seq"]>l["seq"]]
  assert len(finishes)==1,"actual run had no natural terminal or duplicate"
  f=finishes[0];term=f["data"];motion=term["final_motion"];reason=term["reason"]
  assert reason in ("RUN COMPLETE","OUT OF MAP"),"unstable/fake terminal"
  assert motion["map_boundary_policy"]=="regional_local_floor" and motion["physical_bounds"]==[-230.,90.,-70.,250.]
  assert bool(motion["outside_map"])==(reason=="OUT OF MAP")
  if reason=="RUN COMPLETE":
   assert motion["supported"] and motion["rest_seconds"]>=2. and motion["linear_mps"]<=.05 and motion["rim_mps"]<=.05 and motion["rest_drift_m"]<=.08001
  assert math.isfinite(term["path_length"]) and term["path_length"]>0.
  hits=[r["data"] for r in rows if r["event"]=="career_hit" and r["trial"]==trial and l["seq"]<r["seq"]<f["seq"]]
  scores=[r["data"] for r in rows if r["event"]=="score" and r["trial"]==trial and l["seq"]<r["seq"]<f["seq"]]
  physical=[r for r in rows if r["event"]=="contact" and r["trial"]==trial and l["seq"]<r["seq"]<f["seq"]]
  assert physical,"no physical contact evidence"
  valid=[h for h in hits if h["evidence_type"]=="solver_manifold" and math.isfinite(h["evidence_ns"]) and h["evidence_ns"]>0 and h["speed_mps"]>=1.2 and any(s["target"]==h["target"] and s["points"]>0 for s in scores)]
  results.append({"trial":trial,"reason":reason,"path_m":term["path_length"],"score":term["stage_score"],"physical_contact_events":len(physical),"qualified_solver_scored_hits":valid,"terminal_motion":motion})
 assert launches and any(r["qualified_solver_scored_hits"] and r["score"]>0 and r["path_m"]>4. for r in results),"no actual legal source route scored physical solver hit"
 print("PASS actual legal Dingle clean starter, solver-scored target and unchanged physical terminal; no full-stage clearance claim")
 print(json.dumps(results,indent=2))
if __name__=="__main__":main()
