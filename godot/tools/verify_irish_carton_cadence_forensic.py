#!/usr/bin/env python3
"""Read-only forensic: preserve actual carton callbacks and source game delivery order; no normalization/threshold changes."""
import argparse,json,math,pathlib,sys
def need(ok,msg):
 if not ok:raise ValueError(msg)
def decode(p):
 def unique(pairs):
  d={}
  for k,v in pairs:
   if k in d:raise ValueError("duplicate key "+k)
   d[k]=v
  return d
 return [json.loads(l,object_pairs_hook=unique,parse_constant=lambda k:(_ for _ in ()).throw(ValueError(k))) for l in p.read_text().splitlines() if l.strip()]
def actual(base,fps,forensic=True):
 log=(base/"run.log").read_text(errors="replace") if (base/"run.log").exists() else (base/"actual.log").read_text(errors="replace")
 q=[json.loads(l.split(" ",1)[1]) for l in log.splitlines() if l.startswith("IRISH_COMBINED_CAMERA_ROUTE ")]
 need(len(q)==1,"one actual complete ordinary route")
 q=q[0];need(q["heading"]==-25 and q["fps"]==fps and q["arm"]=="positive" and q["case"]=="auto" and q["actual_full_source"]["valid"] and q["actual_physics_ticks"]==1200,"actual independent signed route identity")
 t=decode(base/"trace.jsonl");need(t[0]["event"]=="session_start" and t[-1]["event"]=="session_end" and all(r["seq"]==i+1 for i,r in enumerate(t)),"complete actual original main trace")
 launches=[r for r in t if r["event"]=="launch"];need(len(launches)==1,"one actual launch");tick=launches[0]["physics_tick"]
 h=[{"target":r["data"]["target"],"relative_tick":r["physics_tick"]-tick,"evidence_type":r["data"]["evidence_type"],"evidence_ns":r["data"]["evidence_ns"]} for r in t if r["event"]=="career_hit"]
 raw=[]
 if forensic:
  side=decode(base/"trace.carton-cadence-forensic.jsonl")
  need(side[0]["event"]=="session_start" and side[-1]["event"]=="session_end" and side[-1]["actual_record_count"]==len(side)-2,"complete actual forensic raw sidecar")
  raw=side[1:-1]
  need(all(r["ordinal"]==i+1 for i,r in enumerate(raw)) and all(a["actual_engine_tick"]<=b["actual_engine_tick"] and a["actual_process_frame"]<=b["actual_process_frame"] and a["actual_monotonic_usec"]<=b["actual_monotonic_usec"] for a,b in zip(raw,raw[1:])),"actual raw arrival ordinal/timestamp monotonic")
  need(raw and any(r["event"]=="direct_enter" for r in raw) and any(r["event"]=="actual_game_delivery" for r in raw),"actual recorded direct body enter and game delivery")
 return {"receipt":q,"trace":t,"hits":h,"raw":raw,"launch_tick":tick}
def source_summary(result,ident):
 rows=[r for r in result["raw"] if r["target"]==ident]
 direct=[];tire_side=[];events=[]
 for r in rows:
  d=r["data"];tick=r["actual_engine_tick"]-result["launch_tick"]
  if r["event"]=="integrate_entry":
   for x in d["contacts"]:
    if x["direct"]:direct.append({"tick":tick,"active_step":r["actual_active_step"],"process_frame":r["actual_process_frame"],"ordinal":r["ordinal"],**x})
   events.append({"tick":tick,"active_step":r["actual_active_step"],"event":r["event"],"direct_count":sum(x["direct"] for x in d["contacts"]),"reported":d["reported"],"body_velocity":d["body_velocity"],"previous_velocity":d["previous_velocity"]})
  else:
   if r["event"]=="tire_manifold":tire_side.append({"tick":tick,"active_step":r["actual_active_step"],"process_frame":r["actual_process_frame"],"ordinal":r["ordinal"],**d})
   events.append({"tick":tick,"active_step":r["actual_active_step"],"event":r["event"],"actual_process_frame":r["actual_process_frame"],"ordinal":r["ordinal"],**d})
 pairs=[]
 for a in direct:
  matched=[b for b in tire_side if abs(a["active_step"]-b["active_step"])<=1]
  if matched:
   b=min(matched,key=lambda x:math.dist(a["point"],x["carton_point"])+math.dist(a["collider_point"],x["tire_point"]))
   pairs.append({"actual_carton_ordinal":a["ordinal"],"actual_tire_ordinal":b["ordinal"],"active_step_difference":b["active_step"]-a["active_step"],"carton_point_separation_m":math.dist(a["point"],b["carton_point"]),"tire_point_separation_m":math.dist(a["collider_point"],b["tire_point"]),"carton_impulse_ns":a["impulse_ns"],"tire_impulse_ns":b["actual_impulse_length_ns"],"raw_normal_dot":sum(x*y for x,y in zip(a["normal"],b["raw_normal"]))})
 return {"actual_carton_direct_manifold_rows":direct,"actual_tire_direct_manifold_rows":tire_side,"actual_nearest_paired_raw_manifold_candidates":pairs,"actual_raw_events":events,"actual_credited_hits":[x for x in result["hits"] if x["target"]==ident]}
def main():
 a=argparse.ArgumentParser();a.add_argument("fps30",type=pathlib.Path);a.add_argument("fps120",type=pathlib.Path);a.add_argument("--prior30",type=pathlib.Path);a.add_argument("--prior120",type=pathlib.Path);a.add_argument("--output",type=pathlib.Path);args=a.parse_args()
 result={"actual_forensic_valid":False,"actual_prior_identity_qualified":False,"actual_solver_score_gate_changed":False,"actual_raw_order_preserved":True,"errors":[]}
 try:
  x,y=actual(args.fps30,30),actual(args.fps120,120)
  baseline={}
  if args.prior30 and args.prior120:
   for fps,now,path in ((30,x,args.prior30),(120,y,args.prior120)):
    prior=actual(path,fps,False)
    same=all(now["receipt"][k]==prior["receipt"][k] for k in ("actual_ready_rows","actual_rows","start_position","final")) and now["hits"]==prior["hits"]
    baseline[str(fps)]={"actual_prior_complete_canonical_physical_score_exact":same,"prior_hits":prior["hits"],"actual_hits":now["hits"]}
  exact=bool(baseline) and all(v["actual_prior_complete_canonical_physical_score_exact"] for v in baseline.values())
  ids=sorted({r["target"] for z in (x,y) for r in z["raw"]})
  summaries={ident:{"fps30":source_summary(x,ident),"fps120":source_summary(y,ident)} for ident in ids}
  result.update(actual_forensic_valid=True,actual_prior_identity_qualified=exact,baseline=baseline,actual_target_summaries=summaries,actual_original_30_hits=x["hits"],actual_original_120_hits=y["hits"])
  # No requirement that callback reports match; this is diagnosis, never a
  # release qualification or permission to replace a missing solver witness.
 except Exception as e:result["errors"].append(str(e))
 out=json.dumps(result,indent=2,allow_nan=False);print(out)
 if args.output:args.output.write_text(out+"\n")
 return int(not result["actual_forensic_valid"] or ((args.prior30 or args.prior120) and not result["actual_prior_identity_qualified"]))
if __name__=="__main__":sys.exit(main())
