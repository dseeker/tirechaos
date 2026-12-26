#!/usr/bin/env python3
"""Verify Swiss actual terminal trace; no scoring from unsupported or failed run."""
import json
import math
import sys

rows=[json.loads(line) for line in open(sys.argv[1],encoding="utf-8") if line.strip()]
score=0
hits=set()
launches={}
terminal={}
results={}
for row in rows:
    event,d,trial=row["event"],row["data"],row["trial"]
    if event=="swiss_stage_loaded":
        score=0
        hits.clear()
    elif event=="launch":
        assert trial not in launches
        launches[trial]=row["physics_tick"]
    elif event=="physical_target_hit":
        assert d["id"] not in hits and d["normal_impulse_ns"]>0
        hits.add(d["id"])
        score+=d["base_points"]
        assert d["score"]==score
    elif event=="ledger_reward":
        score+=d["points"]
        assert d["score"]==score
    elif event=="run_complete":
        assert trial in launches and trial not in terminal
        assert d["score"]==score and d["hits"]==len(hits)
        motion=d["final_motion"]
        assert isinstance(motion["fluid_supported"],bool)
        if d["reason"]=="RUN COMPLETE":
            assert row["physics_tick"]-launches[trial]>=8*120
            assert motion["rest_seconds"]>=2 and motion["rest_drift_m"]<=.08
            assert 0<=motion["linear_mps"]<=.18 and 0<=motion["rim_mps"]<=.18
            assert motion["supported"] or motion["sleeping"]
            assert not motion["fluid_supported"], "fixture uses actual solid pad"
        else:
            assert d["reason"]=="OFF MAP" and motion["rest_seconds"]==0
        assert all(math.isfinite(x) for x in motion["position"])
        terminal[trial]=d["reason"]
    elif event=="career_attempt_result":
        assert trial in terminal and not d["passed"] and d["stars"]==0
        results[trial]=d["stars"]
assert list(terminal.values())==["RUN COMPLETE","OFF MAP"] and set(terminal)==set(results)
print("PASS Swiss exact actual trace natural rest and finite off-map failure:",terminal)
