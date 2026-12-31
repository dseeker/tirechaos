#!/usr/bin/env python3
"""Read actual two-sided Jolt manifold diagnostic with unchanged source filters; never score inferred movement."""
import argparse,collections,json,math,pathlib,sys
CASES=(("empty_pail","adult_bike","default"),("football","child_bike","mid"),("orchard_apple","child_bike","default"),("orchard_apple","adult_bike","mid"),("paper_cup","child_bike","mid"),("enamel_cup","child_bike","mid"),("watering_can","adult_bike","default"),("football","child_bike","default"),("farm_lath","adult_bike","default"))
def need(ok,label):
    if not ok:raise ValueError(label)
def norm(x):return math.sqrt(sum(v*v for v in x))
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def filter_reason(r):
    if not all(math.isfinite(x) for x in r["impulse"]) or r["impulse_ns"]<.045:return "impulse"
    if r["actor_age"]<12:return "recent_actor"
    if not all(math.isfinite(x) for k in ("point","other_point","normal") for x in r[k]) or abs(r["normal_length"]-1)>.001:return "invalid_manifold"
    if r["signed_gap_m"]>.0005:return "signed_gap"
    if not all(math.isfinite(x) for x in r["actual_incoming_meta"]) or r["actual_relative_speed_mps"]<1.2:return "relative_speed"
    return "eligible_individual"
def read(q,case):
    recipe,tire,speed=case;rows=q["rows"];raw=q["actual_two_sided_raw_manifolds"];actual=q["contacts"]
    need(q["recipe"]==recipe and q["tire_id"]==tire and q["speed_label"]==speed and q["failures"]==0 and q["isolated_not_gameplay"] and q["actual_actor_inherits_source"] and q["actual_prop_inherits_source"],"actual unchanged source inherited solver callback fixture")
    need(len(rows)==1200 and all(r["step"]==i+1 for i,r in enumerate(rows)) and q["actual_prop_callbacks"]>0 and q["actual_tire_callbacks"]>0,"actual complete 1200 rows and real callbacks (sleeping bodies may stop callbacks)")
    need(all(r["ordinal"]==i+1 for i,r in enumerate(raw)) and all(a["frame"]<=b["frame"] for a,b in zip(raw,raw[1:])),"actual raw interleaved two-side callback order retained")
    byside=collections.defaultdict(list);prop_groups=collections.defaultdict(list);reasons=collections.Counter()
    for r in raw:
        need(r["side"] in ("prop","tire") and all(math.isfinite(x) for k in ("point","other_point","normal","impulse") for x in r[k]),"actual nonfinite source manifold")
        gap=dot(r["normal"],[a-b for a,b in zip(r["point"],r["other_point"])])
        need(math.isclose(gap,r["signed_gap_m"],abs_tol=1e-5) and math.isclose(norm(r["impulse"]),r["impulse_ns"],abs_tol=1e-5) and math.isclose(norm(r["normal"]),r["normal_length"],abs_tol=1e-5),"independent raw signed gap and impulse readback")
        byside[r["side"]].append(r)
        if r["side"]=="prop":
            need(r["direct_source"] and r["actor_id"]==r["source_id"]==q["actor_id"],"actual direct prop recipient/source ID")
            relative=norm([a-b for a,b in zip(r["actual_incoming_meta"],r["actual_previous_prop_velocity"])])
            need(math.isclose(relative,r["actual_relative_speed_mps"],abs_tol=1e-5),"actual pre-impact relative source velocity readback")
            reason=filter_reason(r)
            need(reason==r["source_filter_reason"] or r["source_filter_reason"] in ("parked_or_retired","not_actor"),"actual source filter reason independently reconstructed")
            reasons[r["source_filter_reason"]]+=1
            if reason=="eligible_individual":prop_groups[r["callback"]].append(r)
        else:need(r["direct_prop"] and r["actor_id"]==q["actor_id"],"actual direct tire-side source ID")
    # The original source selects the strongest eligible actual prop-side
    # manifold each callback. Equal impulses retain original first arrival.
    picked=[max(group,key=lambda r:r["impulse_ns"]) for group in prop_groups.values()]
    need(len(picked)==len(actual),"actual original prop callback count equals strongest eligible raw direct solver manifold")
    for p,c in zip(picked,actual):
        need(c["direct"] and c["actor_id"]==q["actor_id"] and c["evidence_type"]=="solver_manifold" and c["frame"]==p["frame"] and c["shape"]==p["own_shape"] and c["other_shape"]==p["other_shape"] and math.isclose(c["impulse_ns"],p["impulse_ns"],abs_tol=1e-8) and math.isclose(c["signed_gap_m"],p["signed_gap_m"],abs_tol=1e-8),"actual source callback identity and strict raw witness unchanged")
    prop_frames={r["frame"] for r in byside["prop"]};tire_frames={r["frame"] for r in byside["tire"]}
    first=lambda rs:rs[0] if rs else None
    return {"actual_prop_raw_rows":len(byside["prop"]),"actual_tire_raw_rows":len(byside["tire"]),"actual_matching_frame_count":len(prop_frames&tire_frames),"actual_prop_only_frames":sorted(prop_frames-tire_frames),"actual_tire_only_frames":sorted(tire_frames-prop_frames),"actual_prop_filter_reasons":dict(reasons),"actual_source_accepted_count":len(actual),"actual_source_qualified":q["actual_qualified"],"actual_prop_moved_m":q["max_prop_movement_m"],"actual_first_prop_raw":first(byside["prop"]),"actual_first_tire_raw":first(byside["tire"]),"actual_max_prop_impulse_ns":max((r["impulse_ns"] for r in byside["prop"]),default=0.),"actual_max_tire_impulse_ns":max((r["impulse_ns"] for r in byside["tire"]),default=0.),"actual_signed_gap_rejected_range_m":[min((r["signed_gap_m"] for r in byside["prop"] if r["source_filter_reason"]=="signed_gap"),default=0.),max((r["signed_gap_m"] for r in byside["prop"] if r["source_filter_reason"]=="signed_gap"),default=0.)]}
def main():
    p=argparse.ArgumentParser();p.add_argument("root",type=pathlib.Path);p.add_argument("--baseline-root",type=pathlib.Path);p.add_argument("--output",type=pathlib.Path);a=p.parse_args()
    reports={};errors=[];baseline={}
    for case in CASES:
        k="/".join(case)
        try:
            q=json.loads((a.root/k/"irish-yard-forensic-witness.json").read_text());reports[k]=read(q,case)
            if a.baseline_root:
                old=json.loads((a.baseline_root/k/"irish-yielding-prop-witness.json").read_text())
                fields=("prop_pos","prop_v","prop_spin","actor_pos","actor_v","actor_spin","actual_prop_contacts")
                same=len(old["rows"])==len(q["rows"]) and all(all(x[f]==y[f] for f in fields) for x,y in zip(old["rows"],q["rows"]))
                baseline[k]={"same_actual_physical_state_trajectory":same,"same_actual_qualification":old["actual_qualified"]==q["actual_qualified"],"original_moved_m":old["max_prop_movement_m"],"forensic_moved_m":q["max_prop_movement_m"]}
        except Exception as e:errors.append(k+": "+str(e))
    result={"actual_forensic_valid":not errors and len(reports)==len(CASES),"actual_baseline_physical_identity_checked":bool(a.baseline_root),"actual_baseline_all_physical_exact":bool(baseline) and all(x["same_actual_physical_state_trajectory"] for x in baseline.values()),"reports":reports,"baseline":baseline,"errors":errors,"source_threshold_changes":False,"live_recipe_qualification":False}
    out=json.dumps(result,indent=2,allow_nan=False);print(out)
    if a.output:a.output.write_text(out+"\n")
    return 0 if result["actual_forensic_valid"] else 1
if __name__=="__main__":sys.exit(main())
