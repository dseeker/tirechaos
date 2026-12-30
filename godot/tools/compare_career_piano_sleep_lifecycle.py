#!/usr/bin/env python3
"""Independent strict actual sleep diagnostic comparator; no simulated evidence."""
import argparse,json,math
from pathlib import Path
def load(p):
    q=json.loads(p.read_text())
    assert q["failures"]==0 and q["checks"]>0, (str(p),q["checks"],q["failures"])
    return q
def canonical(x):
    # Runtime-generated object identities and absolute start frame are not
    # physical values; preserve all positions/velocities/orientations/relative rows.
    if isinstance(x,list):return [canonical(v) for v in x]
    if isinstance(x,dict):return {k:canonical(v) for k,v in x.items() if k not in ("id","actor_id","frame","physics_frame","first_wake_frame")}
    return x
def main():
    p=argparse.ArgumentParser()
    p.add_argument("--kind",choices=["contract","route"],required=True)
    p.add_argument("baseline",type=Path);p.add_argument("positive",type=Path);p.add_argument("negative",type=Path)
    a=p.parse_args();b,y,n=map(load,[a.baseline,a.positive,a.negative])
    assert not b["sleep_review"] and y["sleep_review"] and not n["sleep_review"]
    assert canonical(b)==canonical(n), "explicit dependent negative must restore old source observation"
    if a.kind=="contract":
        assert all(q["isolated_not_gameplay"] and q["natural_settled"] for q in (b,y,n))
        before=lambda q:[canonical(x) for x in q["rows"] if x["phase"]=="settle"]
        assert before(b)==before(y), "initial actual gravity/settle source must remain unchanged"
        assert y["all_sleep_after_resume"] and y["max_resume_drift_m"]<.00001
        rr=[q for q in y["rows"] if q["phase"]=="resume" and q["step"]>0];assert len(rr)==24
        assert all(q["sleeping"] and q["server_sleeping"] and not q["parked"] and not q["freeze"] for q in rr)
        assert y["first_awake_step"]>0 and any(c["direct"] and c["impulse"]>=.045 and c["signed_gap"]<=.0005 for c in y["contacts"])
    else:
        assert all(q["enabled"] and q["diagnostic_only"] and not q["original_cinematic_gate_qualified"] and q["actual_solver_one_x"] and q["actual_no_auto_cinematic"] and q["save_before"]==q["save_after"] and q["samples"][-1]["state"]=="RESULTS" for q in (b,y,n))
        assert b["power_percent_of_slider_span"]==y["power_percent_of_slider_span"]==n["power_percent_of_slider_span"]
        assert b["site"]==y["site"]==n["site"] and b["aim"]==y["aim"]==n["aim"] and b["speed_mps"]==y["speed_mps"]==n["speed_mps"]
        # Positive first physical path before first scored contact and pause is
        # exact. Do not waive differences elsewhere in baseline/negative.
        before=lambda q:[canonical(x) for x in q["samples"][:q["hit_frame"]]]
        assert b["hit_frame"]==y["hit_frame"] and before(b)==before(y)
        s=y["second"];assert s["attempted"] and s["first_terminal"]["parked_sleeping"]
        assert s["precontact_sleep_rows"]>0 and s["max_second_movement_m"]>.05
        assert s["first_terminal"]["id"]==s["before_continue"]["id"]==s["after_continue"]["id"]==s["before_launch"]["id"]==s["after_launch"]["id"]
        assert s["after_launch"]["sleeping"] and s["after_launch"]["server_sleeping"]
        assert any(c["direct"] and c["impulse"]>=.045 and c["signed_gap"]<=.0005 for c in s["contacts"])
        assert any(q["ledger"] for q in s["rows"])
    print(json.dumps({"strict_actual_sleep_diagnostic":True,"kind":a.kind,"all_profiles_success":True,"negative_matches_baseline":True,"normal_cinematic_qualified":False,"fracture_qualified":False},sort_keys=True))
if __name__=="__main__":main()
