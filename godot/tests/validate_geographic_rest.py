#!/usr/bin/env python3
"""Check true-scale Everest actual score and non-terminal valley trace."""
import argparse
import json

p=argparse.ArgumentParser(description=__doc__)
p.add_argument("trace")
p.add_argument("--require-valley-continuation",action="store_true")
a=p.parse_args()
rows=[json.loads(line) for line in open(a.trace,encoding="utf-8") if line.strip()]
score=0
hits=set()
milestones={}
results={}
continued=False
for row in rows:
    e,d,t=row["event"],row["data"],row["trial"]
    if e=="everest_stage_loaded":
        score=0
        hits.clear()
    elif e=="physical_target_hit":
        assert d["id"] not in hits and d["normal_impulse_ns"]>0
        hits.add(d["id"])
        score+=d["base_points"]
        assert score==d["score"]
    elif e=="ledger_reward":
        score+=d["points"]
        assert score==d["score"]
    elif e=="valley_milestone":
        assert t not in milestones and t not in results and d["points"]==0
        milestones[t]=d["path_m"]
    elif e=="run_complete":
        assert d["score"]==score and d["hits"]==len(hits)
        assert d["valley_seen"]==(t in milestones)
        assert d["reason"] in ("RUN COMPLETE","OFF MAP","UNSTABLE")
        results[t]=d["reason"]
        if d["reason"]=="RUN COMPLETE":
            motion=d["final_motion"]
            assert motion["rest_seconds"]>=2.0 and motion["rest_drift_m"]<=.08
            assert motion["linear_mps"]<=.18 and motion["rim_mps"]<=.18
            assert motion["supported"] or motion["sleeping"]
        if t in milestones and d["path_m"]>milestones[t]+100:
            continued=True
    elif e=="career_attempt_result":
        assert t in results
        if d["passed"]:
            assert results[t]=="RUN COMPLETE"
        if results[t]!="RUN COMPLETE":
            assert not d["passed"] and d["stars"]==0
assert results
if a.require_valley_continuation:
    assert continued and any(results[t]=="OFF MAP" for t in milestones if t in results)
print(json.dumps({"results":results,"milestones":milestones,"unique_hits":len(hits),"score":score,"continued_beyond_valley":continued},indent=2))
print("Geographic physical score and terminal invariants passed.")
