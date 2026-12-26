#!/usr/bin/env python3
"""Actual three local Jolt run-complete events, through browser validator."""
import copy
import json
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"tools"))
from test_web import validate_physical_finish

marker="REST TERMINAL JSON "
rows=[json.loads(line[len(marker):]) for line in Path(sys.argv[1]).read_text().splitlines() if line.startswith(marker)]
assert len(rows)==3
last=0
for row in rows:
    d,c=row["terminal"],row["countdown"]
    motion=d["final_motion"]
    validate_physical_finish(d,c)
    assert c["score"]==d["stage_score"] and not c["passed"] and c["hits"]==0
    assert motion["distance_pb_before_points"]==last
    last=motion["distance_pb_after_points"]
assert rows[0]["terminal"]["bonus"]>0
assert rows[1]["terminal"]["bonus"]==0
assert rows[2]["terminal"]["bonus"]>0
assert rows[1]["terminal"]["stage_score"]==rows[0]["terminal"]["stage_score"]
for label,change in [
    ("repeat full distance bonus",lambda d:d.update(bonus=int(d["distance"]*2))),
    ("forged PB after",lambda d:d["final_motion"].update(distance_pb_after_points=999)),
    ("negative PB before",lambda d:d["final_motion"].update(distance_pb_before_points=-1)),
    ("strip PB telemetry",lambda d:d["final_motion"].pop("distance_pb_after_points")),
]:
    row=copy.deepcopy(rows[1]);change(row["terminal"])
    try:validate_physical_finish(row["terminal"],row["countdown"])
    except (AssertionError, KeyError, TypeError, ValueError):print("PASS reject",label)
    else:raise AssertionError(label)
print("PASS browser physical-terminal validator: actual first/rested PB repeat/improvement, 4 malformed events rejected")
