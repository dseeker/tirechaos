#!/usr/bin/env python3
"""Actual independent registered carton queue proof; raw arrival kept separate, no threshold/identity waiver."""
from __future__ import annotations
import argparse,json,math,pathlib,sys
from verify_irish_combined_camera_owner import route, normalized_trace,PHYSICAL,read_one
from verify_fragment_contact_sidecar import decode
def need(ok,msg):
 if not ok:raise ValueError(msg)
def raw_order(rows,launch):
 return [{"event":r["event"],"ordinal":r["ordinal"],"target":r["target"],"relative_tick":r["actual_engine_tick"]-launch,"actual_active_step":r["actual_active_step"],"data":r["data"]} for r in rows]
def parse(root,arm,twin,fps,h):
 base=root/arm/twin;path=base/"positive"/f"fps{fps}"/"auto"/f"h{h}"
 out=route(base,"positive",fps,"auto",h);q=out["receipt"]
 need(q["actual_carton_queue_arm"]==arm and q["actual_carton_queue_twin"]==twin,"actual independent source flag/twin")
 live=q["actual_carton_queue"];enabled=arm=="positive"
 need(live["actual_runtime"]==enabled and live["actual_tire_owner"]==enabled and live["actual_cli"]==(None if arm=="stock" else enabled) and live["actual_registered_cartons"]>0 and live["actual_queued_cartons"]==(live["actual_registered_cartons"] if enabled else 0),"actual registered source queue readback")
 raw=decode(path/"trace.carton-cadence-forensic.jsonl")
 need(raw[0]["event"]=="session_start" and raw[-1]["event"]=="session_end" and raw[-1]["actual_record_count"]==len(raw)-2 and len(raw)>2,"complete original raw source sidecar")
 raw=raw[1:-1]
 need(all(r["ordinal"]==i+1 for i,r in enumerate(raw)) and all(a["actual_engine_tick"]<=b["actual_engine_tick"] and a["actual_process_frame"]<=b["actual_process_frame"] and a["actual_monotonic_usec"]<=b["actual_monotonic_usec"] for a,b in zip(raw,raw[1:])),"actual raw original arrival order and wall/engine timestamps")
 tr=out["trace"];launch=next(r["physics_tick"] for r in tr if r["event"]=="launch")
 selected=[r for r in tr if r["event"]=="irish_carton_solver_queue"]
 raw_selected=[r for r in raw if r["event"]=="queue_actual_selected"]
 offers=[r for r in raw if r["event"]=="queue_actual_offer"]
 snapshots=[r for r in raw if r["event"]=="queue_actual_body_snapshot"]
 impacts=[r for r in tr if r["event"]=="career_light_carton_impact"]
 selected_receipts=[]
 if not enabled:
  need(not selected and not raw_selected and not offers and not snapshots,"stock/explicit negative legacy source unchanged (no queue)")
 else:
  need(selected and len(selected)==len(raw_selected) and len({r["data"]["target"] for r in selected})==len(selected),"one selected actual record per broken physical target; no duplicates")
  need([r["data"] for r in selected]==[r["data"] for r in raw_selected],"canonical actual selected direct evidence matches original durable selected source records")
  for r in selected:
   d=r["data"];id=d["target"];step=d["source_active_step"];tick=r["physics_tick"]
   need(d["actual_body_snapshot_step"]==step and d["evidence_type"]=="solver_manifold" and d["impulse_ns"]>=.055 and d["relative_speed_mps"]>=1.2 and d["relative_energy_j"]>=.055,"exact inherited genuine solver thresholds and actual same-active-step body snapshot")
   offer=[x for x in offers if x["target"]==id and x["data"]["source_active_step"]==step and x["data"]["kind"]=="manifold" and x["data"]["source"]==d["source_side"] and x["data"]["direct"]==d["direct"] and all(x["data"][k]==d[k] for k in ("point","other_contact","normal","impulse") if k!="point") and x["data"]["point"]==d["contact"]]
   need(offer,"genuine actual original offered source manifold vector, normal and both contact points")
   witness=[x for x in snapshots if x["target"]==id and x["data"]["source_active_step"]==step and all(x["data"][k]==d[k] for k in ("body_before","body_after","body_spin_before","body_spin_after")) and x["data"]["actual_transform"]==d["actual_body_transform"]]
   if not witness:
    witness=[x for x in raw if x["target"]==id and x["event"]=="integrate_entry" and x["actual_active_step"]==step and x["data"]["previous_velocity"]==d["body_before"] and x["data"]["body_velocity"]==d["body_after"] and x["data"]["previous_spin"]==d["body_spin_before"] and x["data"]["body_angular"]==d["body_spin_after"] and x["data"]["body_position"]==d["actual_body_transform"][3]]
   need(witness,"independent actual same-step body callback snapshot (not stale/inferred)")
   if d["source_side"]=="tire":
    need(d["direct"],"tire-side record is actual direct tire actor")
    mirrored=[x for x in raw if x["target"]==id and x["event"]=="tire_manifold" and x["actual_active_step"]==step and x["data"]["carton_point"]==d["contact"] and x["data"]["tire_point"]==d["other_contact"] and [-v for v in x["data"]["raw_normal"]]==d["normal"] and [-v for v in x["data"]["actual_impulse"]]==d["impulse"] and x["data"]["actual_impulse_length_ns"]==d["impulse_ns"]]
    need(mirrored,"actual tire-side raw direct manifold matches mirrored carton orientation exactly")
   else:
    need(d["source_side"]=="carton","genuine original carton-side solver fallback only")
   hit=[x for x in impacts if x["data"]["target"]==id and x["physics_tick"]==tick and x["data"]["evidence_type"]=="solver_manifold" and x["data"]["direct"]==d["direct"] and x["data"]["impact_impulse_ns"]==d["impulse_ns"] and x["data"]["relative_speed_mps"]==d["relative_speed_mps"] and x["data"]["relative_energy_j"]==d["relative_energy_j"] and x["data"]["carton_before"]==d["body_before"] and x["data"]["carton_after"]==d["body_after"] and x["data"]["carton_spin_before"]==d["body_spin_before"] and x["data"]["carton_spin_after"]==d["body_spin_after"] and x["data"]["position"]==d["actual_body_transform"][3]]
   need(len(hit)==1,"one actual physical fragment release from same measured post body state")
   if d["direct"]:
    h0=[x for x in tr if x["event"]=="career_hit" and x["physics_tick"]==tick and x["data"]["target"]==id and x["data"]["evidence_type"]=="solver_manifold" and x["data"]["evidence_ns"]==d["impulse_ns"]]
    need(len(h0)==1,"one genuine direct scored solver result, no duplicate")
   selected_receipts.append({"target":id,"relative_tick":tick-launch,**d})
  for hit in impacts:
   d=hit["data"]
   if d["evidence_type"]=="solver_manifold":need(sum(x["data"]["target"]==d["target"] and x["physics_tick"]==hit["physics_tick"] for x in selected)==1,"no separate unqueued duplicate manifold credit")
   elif d["evidence_type"]=="solver_body_delta":
    need(any(x["target"]==d["target"] and x["event"]=="queue_actual_original_fallback" and x["actual_engine_tick"]==hit["physics_tick"] for x in raw) and not any(x["data"]["target"]==d["target"] for x in selected),"genuine original body-enter fallback never promoted to solver")
 if enabled and h==-25:
  fan=[x for x in selected_receipts if x["target"]=="B0-STARTER-FAN-25"]
  need(len(fan)==1 and fan[0]["source_side"]=="tire" and fan[0]["direct"] and fan[0]["impulse_ns"]>=.055 and (fan[0]["target"] in q["final"]["ledger"]),"actual previously omitted genuine FAN25 direct solver witness scored once")
 return {"q":q,"trace":tr,"frag":out["raw"],"raw":raw_order(raw,launch),"selected":selected_receipts,"actual_render":out["render"]}
def same_authoritative(x,y):
 return all(x["q"][k]==y["q"][k] for k in ("actual_ready_rows","actual_rows","start_position","final")) and x["selected"]==y["selected"]
def main():
 a=argparse.ArgumentParser();a.add_argument("root",type=pathlib.Path);a.add_argument("--prior",type=pathlib.Path);a.add_argument("--output",type=pathlib.Path);a=a.parse_args()
 cases=[("positive",t,f,-25) for t in ("a","b") for f in (30,120)]+[("positive","a",f,0) for f in (30,120)]+[(arm,"a",120,h) for arm in ("stock","negative") for h in (-25,0)]
 r={};errors=[];strict=[];pairs={};historical={}
 for case in cases:
  try:r[case]=parse(a.root,*case)
  except Exception as e:errors.append(str(case)+": "+str(e))
 comparisons=[(("positive","a",f,-25),("positive","b",f,-25)) for f in (30,120)]+[(("positive",t,30,-25),("positive",t,120,-25)) for t in ("a","b")]+[(("positive","a",30,0),("positive","a",120,0))]+[(("stock","a",120,h),("negative","a",120,h)) for h in (-25,0)]
 for x0,y0 in comparisons:
  try:
   x,y=r[x0],r[y0];need(same_authoritative(x,y),"actual authoritative fresh physical/canonical/ledger and selected source score mismatch")
   pairs[str((x0,y0))]=True
   if x["raw"]!=y["raw"]:strict.append(str((x0,y0))+" actual original source callback arrival order/payload")
   if x["frag"]!=y["frag"]:strict.append(str((x0,y0))+" actual original fragment callback order/payload")
   if normalized_trace(x["trace"])!=normalized_trace(y["trace"]):strict.append(str((x0,y0))+" original complete canonical trace")
  except Exception as e:errors.append(str((x0,y0))+": "+str(e))
 if a.prior:
  for f in (30,120):
   try:
    prior=read_one(a.prior/f"irish-combined-ready-camera-group-hzero{f}"/"routes"/"positive"/f"fps{f}"/"auto"/"h0"/"run.log","IRISH_COMBINED_CAMERA_ROUTE ")
    q=r[("positive","a",f,0)]["q"];same=all(q[k]==prior[k] for k in ("actual_ready_rows","actual_rows","start_position","final"))
    need(same,"actual existing genuine default physical/canonical/score changed")
    historical[str(f)]={"actual_prior_default_exact":True}
   except Exception as e:errors.append("original default "+str(f)+": "+str(e))
 valid=not errors and len(r)==len(cases) and len(pairs)==len(comparisons)
 result={"actual_authoritative_solver_score_valid":valid,"actual_complete_strict_raw_canonical_valid":valid and not strict,"actual_route_count":len(r),"actual_fresh_authoritative_pairs":pairs,"actual_existing_default_motion":historical,"actual_routes":[{"arm":arm,"twin":t,"fps":f,"heading":h,"final":x["q"]["final"],"selected":x["selected"],"actual_raw_source_count":len(x["raw"])} for (arm,t,f,h),x in r.items()],"errors":errors,"strict_errors":strict,"public_release_eligible":False}
 out=json.dumps(result,indent=2,allow_nan=False);print(out)
 if a.output:a.output.write_text(out+"\n")
 return int(not result["actual_complete_strict_raw_canonical_valid"])
if __name__=="__main__":sys.exit(main())
