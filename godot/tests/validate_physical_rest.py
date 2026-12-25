#!/usr/bin/env python3
"""Verify actual staged solver trace: continued motion and scoring, no fake finish."""
import json
import sys
from collections import Counter

rows = [json.loads(row) for row in open(sys.argv[1], encoding="utf-8") if row.strip()]
milestones = {}
completed = {}
bonuses = Counter()
post_valley = set()
for row in rows:
    event, data, trial = row["event"], row["data"], row["trial"]
    if event == "valley_milestone":
        assert trial not in milestones and trial not in completed
        assert data["speed_mps"] > 1 and data["points"] == 250
        milestones[trial] = row["seq"]
    elif event == "style_bonus" and data["kind"] == "VALLEY MILESTONE":
        bonuses[trial] += 1
        assert data["points"] == 250
    elif event == "score" and trial in milestones:
        assert trial not in completed and row["seq"] > milestones[trial]
        if data["target"] == "B0-POST-VALLEY-FIXTURE":
            post_valley.add(trial)
    elif event == "run_complete":
        assert trial not in completed
        reason = data["reason"]
        motion = data["final_motion"]
        assert reason in ("RUN COMPLETE", "OUT OF MAP")
        assert data["valley_seen"] == (trial in milestones)
        if reason == "RUN COMPLETE":
            assert motion["rest_seconds"] >= 2.0
            assert motion["linear_mps"] <= 0.18 and motion["rim_mps"] <= 0.18
            assert motion["rest_drift_m"] <= 0.08
            assert motion["supported"] or motion["sleeping"]
        else:
            assert data["bonus"] == 0 and motion["linear_mps"] > 1.0
        completed[trial] = reason
    elif event == "career_auto_countdown":
        assert trial in completed and data["duration_real_s"] == 3.0
assert len(milestones) == 1 and set(milestones) == post_valley
assert dict(bonuses) == {trial: 1 for trial in milestones}
assert set(completed.values()) == {"RUN COMPLETE", "OUT OF MAP"}
print("PASS: one physical valley milestone, actual post-valley target score, true rest and moving off-map failure; countdown follows genuine terminal state.")
