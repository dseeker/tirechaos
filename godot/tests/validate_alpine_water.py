#!/usr/bin/env python3
"""Verify the water telemetry jointly with normal score/physics invariants."""
import argparse
import collections
import json
import math
from validate_descent_trace import validate

def water_trace(path, require_natural_finish=False):
    validate(path, require_launch=True, require_impact=False)
    stage = None
    active_pond = -1
    visited = set()
    n_entries = n_skips = 0
    waiting_spray = None
    level_by_pond = {}
    counts = collections.Counter()
    all_pond_finish = False
    for event in map(json.loads, open(path, encoding="utf-8")):
        name, data = event["event"], event["data"]
        counts[name] += 1
        if name == "stage_loaded":
            stage = data["biome"]
        if name == "launch":
            active_pond = -1
            visited.clear()
            n_entries = n_skips = 0
            waiting_spray = None
        elif name == "water_entry":
            assert stage == 4 and active_pond == -1, data
            pond = data["pond"]
            level = data["water_level"]
            assert 0 <= pond <= 3 and math.isfinite(level), data
            if pond in level_by_pond:
                assert math.isclose(level_by_pond[pond], level, abs_tol=.001), data
            level_by_pond[pond] = level
            active_pond = pond
            visited.add(pond)
            n_entries += 1
            n_skips += int(data["skip"])
            waiting_spray = data
        elif name == "water_spray":
            assert waiting_spray is not None, data
            assert data["pond"] == waiting_spray["pond"] == active_pond
            assert data["skip"] == waiting_spray["skip"]
            assert math.isclose(data["position"][1], waiting_spray["water_level"], abs_tol=.001)
            assert all(math.isfinite(x) for x in data["position"])
            assert 0 <= data["vertical_speed"] <= data["speed"] + 1e-4
            waiting_spray = None
        elif name == "water_exit":
            assert data["pond"] == active_pond and active_pond >= 0, data
            active_pond = -1
        elif name == "run_complete" and stage == 4:
            assert data["water_entries"] == n_entries and data["water_skips"] == n_skips, data
            assert data["ponds_visited"] == len(visited), data
            if data["reason"] == "RUN COMPLETE" and data.get("valley_seen", False) and {0, 1, 3} <= visited:
                all_pond_finish = True
    assert counts["water_entry"] == counts["water_spray"] > 0
    if require_natural_finish:
        assert all_pond_finish, "no completed natural run visited all three central ponds"
        assert set(level_by_pond) == {0, 1, 2, 3}
        assert level_by_pond[0] > level_by_pond[1] > level_by_pond[2] > level_by_pond[3]
    print(json.dumps({"water_entries": counts["water_entry"], "water_exits": counts["water_exit"],
                      "sprays": counts["water_spray"], "pond_levels_m": level_by_pond,
                      "all_central_finish": all_pond_finish}, indent=2))
    print("Water-entry, exit, spray, level, visited-site and score invariants passed.")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("path")
    parser.add_argument("--require-natural-finish", action="store_true")
    args = parser.parse_args()
    water_trace(args.path, args.require_natural_finish)
