#!/usr/bin/env python3
"""Validate actual native terminal events with the same browser validator.

Controlled Jolt rest / physical boundary fixtures are real game events. The
explicitly labeled malformed and boundary arithmetic cases below are pure
validator probes: never replayed into the game or used as real run evidence.
"""
import argparse
import copy
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
from test_web import validate_physical_finish, validate_terminal


def require_rejected(label, data, countdown, active_map):
    try:
        validate_physical_finish(data, countdown, active_map)
    except (AssertionError, KeyError, TypeError, ValueError):
        print("PASS rejected", label)
        return 1
    raise AssertionError(f"Accepted invalid terminal: {label}: {data}")


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("trace", type=Path)
    ap.add_argument("log", type=Path)
    args = ap.parse_args()
    marker = "TERMINAL ACTIVE MAP "
    active = next(json.loads(line.split(marker, 1)[1]) for line in args.log.read_text().splitlines() if marker in line)
    rows = [json.loads(line) for line in args.trace.read_text().splitlines() if line.strip()]
    actual = {}
    for row in rows:
        kind = row["event"]
        if kind in ("run_complete", "career_auto_countdown", "career_auto_return"):
            attempt = actual.setdefault(row["trial"], {})
            assert kind not in attempt, row
            attempt[kind] = row
    expected = 1 if active["natural"] else 2
    assert len(actual) == expected, actual
    results = {}
    for trial, events in actual.items():
        finish = events["run_complete"]
        count = events["career_auto_countdown"]
        ready = events["career_auto_return"]
        data, countdown = finish["data"], count["data"]
        validate_physical_finish(data, countdown, active)
        assert finish["seq"] < count["seq"] < ready["seq"], events
        assert countdown["duration_real_s"] == 3 and abs(ready["data"]["delay_real_s"] - 3) < .02, events
        assert countdown["stage"] == active["biome"] == ready["data"]["stage"], events
        assert countdown["score"] == data["stage_score"] == ready["data"]["score"], events
        assert countdown["hits"] == ready["data"]["hits"] and countdown["shots_left"] == ready["data"]["shots_left"], events
        results[data["reason"]] = (data, countdown)
        if active["natural"]:
            validate_terminal({"run_id": trial, "data": data}, {"run_id": trial, "data": countdown}, active)
        print("PASS actual terminal", trial, data["reason"], json.dumps(data["final_motion"], sort_keys=True), "score", data["stage_score"])
    if not active["natural"]:
        assert set(results) == {"RUN COMPLETE", "OUT OF MAP"}, results
        rest, rc = results["RUN COMPLETE"]
        out, oc = results["OUT OF MAP"]
        rejected = 0
        for label, key, value in [
            ("false outside report", "outside_map", True),
            ("forged map type", "regional_map", not rest["final_motion"]["regional_map"]),
            ("forged vertical policy", "map_boundary_policy", "legacy_local_floor" if active["regional_map"] else "regional_absolute_floor"),
            ("wrong active bounds", "physical_bounds", [-1, 1, -1, 1]),
            ("inverted bounds", "physical_bounds", [1, -1, 0, 1]),
            ("non-finite position", "position", [float("nan"), 0, 0]),
            ("non-finite floor", "ground_y", float("inf")),
            ("unrested hold", "rest_seconds", 1.98),
            ("ongoing linear motion", "linear_mps", .25),
            ("ongoing spin", "rim_mps", .25),
            ("ongoing slow drift", "rest_drift_m", .20),
            ("untrusted bonus distance", "score_distance_m", rest["distance"] + 100),
        ]:
            d = copy.deepcopy(rest); d["final_motion"][key] = value
            rejected += require_rejected(label, d, rc, active)
        d = copy.deepcopy(rest);d["final_motion"]["supported"] = d["final_motion"]["sleeping"] = False
        rejected += require_rejected("unsupported apex is not rest", d, rc, active)
        for reason in ("UNSTABLE", "VALLEY REACHED", "TIMEOUT"):
            d = copy.deepcopy(rest);d["reason"] = reason
            rejected += require_rejected(reason, d, rc, active)
        d = copy.deepcopy(rest);d["bonus"] += 1
        rejected += require_rejected("wrong rest bonus", d, rc, active)
        if rest["final_motion"].get("distance_bonus_policy") == "stage_rested_pb":
            d = copy.deepcopy(rest);d["final_motion"]["distance_pb_after_points"] += 1
            rejected += require_rejected("forged rested PB after", d, rc, active)
            d = copy.deepcopy(rest)
            previous = d["final_motion"]["distance_pb_after_points"]
            d["final_motion"]["distance_pb_before_points"] = previous
            d["bonus"] = 0
            validate_physical_finish(d, rc, active)
            d["bonus"] = 1
            rejected += require_rejected("repeat rested PB cannot award points", d, rc, active)
        d = copy.deepcopy(out);d["bonus"] = 1
        rejected += require_rejected("off-map bonus", d, oc, active)
        c = dict(oc, passed=True)
        rejected += require_rejected("off-map falsely passed", out, c, active)
        d = copy.deepcopy(out);d["final_motion"]["position"] = rest["final_motion"]["position"];d["final_motion"]["outside_map"] = False
        rejected += require_rejected("inside falsely terminated as boundary", d, oc, active)
        # Pure arithmetic tests on actual captured dynamic extent; strict
        # inequalities mean exactly the limit is inside, 1mm beyond outside.
        xmin, xmax, zmin, zmax = active["physical_bounds"]
        regional = active["regional_map"]
        margin = 0 if regional else 1
        d = copy.deepcopy(rest);d["final_motion"]["position"][0] = xmax + margin
        validate_physical_finish(d, rc, active)
        d["final_motion"]["position"][0] += .001
        rejected += require_rejected("beyond actual positive X extent", d, rc, active)
        d = copy.deepcopy(rest); floor = -35 if active["map_boundary_policy"] == "regional_absolute_floor" else d["final_motion"]["ground_y"] - 10
        d["final_motion"]["position"][1] = floor
        validate_physical_finish(d, rc, active)
        d["final_motion"]["position"][1] -= .001
        rejected += require_rejected("below actual vertical failure floor", d, rc, active)
        if regional:
            # Both strings are structurally valid regional policies. READY
            # witness must reject swapping the actual Caldera/generic one.
            d = copy.deepcopy(rest)
            d["final_motion"]["map_boundary_policy"] = "regional_local_floor" if active["map_boundary_policy"] == "regional_absolute_floor" else "regional_absolute_floor"
            rejected += require_rejected("swapped valid regional floor policy", d, rc, active)
            d = copy.deepcopy(rest);cap = d["final_motion"]["distance_bonus_cap_m"]
            d["distance"] = cap + 250;d["final_motion"]["score_distance_m"] = d["distance"];d["bonus"] = int(d["distance"] * 2)
            rejected += require_rejected("uncapped regional scoring", d, rc, active)
            d["final_motion"]["score_distance_m"] = cap
            if d["final_motion"].get("distance_bonus_policy") == "stage_rested_pb":
                before = d["final_motion"]["distance_pb_before_points"]
                d["final_motion"]["distance_pb_after_points"] = max(before, int(cap * 2))
                d["bonus"] = d["final_motion"]["distance_pb_after_points"] - before
            else:
                d["bonus"] = int(cap * 2)
            validate_physical_finish(d, rc, active)
        else:
            d = copy.deepcopy(rest);d["final_motion"]["distance_bonus_cap_m"] = 1
            rejected += require_rejected("false compact cap", d, rc, active)
        print("PASS pure validator malformed events", rejected, "(not actual gameplay)")
    else:
        # Use the actual browser-equivalent first-run result to prove its
        # event pair gate fails malformed run IDs, scores, hits, shots, timer.
        original, count = next(iter(results.values()))
        base = {"run_id": 1, "data": original};c0 = {"run_id": 1, "data": count}
        rejected = 0
        for label, a, b in [("wrong run id", dict(base, run_id=2), c0),
                            ("wrong countdown score", base, dict(c0, data=dict(count, score=count["score"] + 1))),
                            ("missing unique hits", base, dict(c0, data=dict(count, hits=0))),
                            ("wrong remaining shots", base, dict(c0, data=dict(count, shots_left=3))),
                            ("wrong countdown timer", base, dict(c0, data=dict(count, duration_real_s=9))),
                            ("wrong countdown stage", base, dict(c0, data=dict(count, stage=count["stage"] + 1)))]:
            try:
                validate_terminal(a, b, active)
            except AssertionError:
                rejected += 1;print("PASS rejected natural event mutation", label)
            else:
                raise AssertionError(f"Accepted {label}")
        print("PASS pure browser gate mutations", rejected, "(not actual gameplay)")
    print("TERMINAL TELEMETRY TRACE PASS", active)


if __name__ == "__main__":
    main()
