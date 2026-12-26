#!/usr/bin/env python3
"""Independent real aim and supported-rest check for the Highland clean route."""
import argparse
import collections
import json
import math
from pathlib import Path
import sys

from validate_career_hits import validate as validate_hits, GOALS, HITS
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"tools"))
from test_web import validate_physical_finish

MARKER="HIGHLAND INTENTIONAL LAUNCH "

def validate(trace:Path,log:Path):
    rows=[json.loads(line) for line in trace.read_text().splitlines() if line.strip()]
    assert rows and [row["seq"] for row in rows]==list(range(1,len(rows)+1)), "incomplete event sequence"
    source=next(row["data"] for row in rows if row["event"]=="highland_survey_source")
    min_x,min_z,max_x,max_z=source["playable_bounds_xz"]
    active={"physical_bounds":[min_x,max_x,min_z,max_z],"regional_map":True,"map_boundary_policy":"regional_absolute_floor"}
    aimed=[json.loads(line[len(MARKER):]) for line in log.read_text().splitlines() if line.startswith(MARKER)]
    trials=collections.defaultdict(dict)
    hits=collections.defaultdict(set)
    for row in rows:
        kind,trial,data=row["event"],row["trial"],row["data"]
        if kind in ("launch","run_complete","career_attempt_result","career_auto_countdown"):
            assert kind not in trials[trial],(kind,trial)
            trials[trial][kind]=data
        elif kind=="career_hit":
            hits[trial].add(data["target"])
    assert 1<=len(aimed)<=16 and len(trials)==len(aimed), (len(aimed),len(trials))
    matched=set()
    for control,(trial,events) in zip(aimed,sorted(trials.items())):
        launch,finish,result,countdown=(events[k] for k in ("launch","run_complete","career_attempt_result","career_auto_countdown"))
        assert launch["stage"]==1 and launch["career_mode"]==0 and launch["career_tire_id"]=="wheelbarrow",launch
        assert launch["career_ability_id"]=="" and launch["career_fitting"]=="stock",launch
        aim=(math.degrees(launch["aim"])+90)%360
        assert abs((aim-control["user_aim_deg"]+180)%360-180)<.051,(launch,control)
        assert math.isclose(launch["speed"],control["user_power_mps"],abs_tol=.001), (launch,control)
        assert 5<=control["horizontal_distance_m"]<=16,control
        assert finish["reason"]=="RUN COMPLETE",finish
        validate_physical_finish(finish,countdown,active)
        assert result["attempt"]["stage"]==1 and result["attempt"]["mode"]==0,result
        if control["target"] in hits[trial]: matched.add(control["target"])
        print("PASS actual intended control and supported rest",trial,control["target"],"aim",round(aim,2),
              "hit",control["target"] in hits[trial],"rest_s",finish["final_motion"]["rest_seconds"])
    proof=validate_hits(trace)
    final=trials[max(trials)]["career_attempt_result"]
    assert final["passed"] and final["score"]>=GOALS[1] and final["hits"]>=HITS[1] and final["stars"]>0,final
    assert len(matched)>=3 and any(clear["stage"]==1 for clear in proof["qualified_clears"]), (matched,proof)
    print("PASS actual distinct intended target contacts",sorted(matched))
    print("PASS actual qualified Highland clean route",json.dumps(proof,sort_keys=True))

if __name__=="__main__":
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("trace",type=Path);ap.add_argument("log",type=Path)
    args=ap.parse_args();validate(args.trace,args.log)
