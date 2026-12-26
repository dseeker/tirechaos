#!/usr/bin/env python3
"""Check causal Storm scoring, unique hits, release count, physical states and results."""
import argparse
import collections
import json
import math
from pathlib import Path

def validate(path: Path, rest_policy: str = "any") -> dict:
    records = [json.loads(x) for x in path.read_text().splitlines() if x.strip()]
    assert records[0]["event"] == "session_start" and records[-1]["event"] == "session_end", "trace not closed"
    seq, clock, ticks = 0, 0, 0
    expected, released = 0, 0
    hits, subtotal, chain = {}, 0, 0
    fractures = set()
    bursts = set()
    burst_targets = set()
    verified_barrels = set()
    requires_barrel_proof = False
    active_map = 0
    regional_hazards = set()
    regional_drag = set()
    objects, budget, pattern = 0, 0, ""
    results = []
    preview = False
    counts = collections.Counter()
    rest_witness = None
    for r in records:
        assert r["seq"] == seq + 1 and r["physics_tick"] >= ticks and r["monotonic_usec"] >= clock
        seq, ticks, clock = r["seq"], r["physics_tick"], r["monotonic_usec"]
        e, d = r["event"], r["data"]
        counts[e] += 1
        if e in ("invalid_body", "invalid_prop_body"):
            raise AssertionError(d)
        if e == "plan_confirm":
            preview, expected, objects, budget, pattern = d["preview"], d["tires"], d["objects"], d["budget"], d["pattern"]
            assert 0 < objects <= 50 and 0 < budget <= 100
            assert expected in ([5] if preview else [100, 300, 500])
            released, hits, subtotal, chain = 0, {}, 0, 0
            fractures = set()
            bursts = set()
            burst_targets = set()
            verified_barrels = set()
            requires_barrel_proof = d.get("barrel_contact_model", 1) >= 2
            active_map = d.get("map", 0)
            rest_witness = None
            if rest_policy != "any":
                assert d.get("rest_policy") == rest_policy, "unexpected storm rest configuration"
            regional_hazards = set()
            regional_drag = set()
        elif e == "tire_release":
            assert released < d["released"] <= expected == d["planned"]
            released = d["released"]
            assert 0 < d["active"] <= released
            assert all(math.isfinite(x) for x in d["position"] + d["velocity"])
        elif e == "target_hit":
            target = d["target"]
            assert target not in hits and 0 <= target < objects
            depth = d["depth"]
            if d["direct"]:
                assert depth == 0 and d["source"] == -1
            else:
                assert d["source"] in hits and depth == hits[d["source"]] + 1
                chain += 1
            if d.get("method") == "burst":
                assert not d["direct"] and d["source"] in bursts
                burst_targets.add(target)
            hits[target] = depth
            multiplier = 1 if depth == 0 else (2 if depth <= 2 else (5 if depth <= 5 else 10))
            assert multiplier == d["multiplier"]
            assert d["points"] == [20, 60, 100][d["kind"]] * multiplier
            assert d["speed"] >= 0.8
            assert all(math.isfinite(x) for x in d["position"])
            subtotal += d["points"]
            assert subtotal == d["subtotal"]
        elif e == "crate_fractured":
            assert d["target"] in hits and d["target"] not in fractures and d["fragments"] == 2 and d["speed"] >= 4
            fractures.add(d["target"])
        elif e == "barrel_impact_verified":
            assert d["target"] in hits and d["target"] not in verified_barrels
            assert d["threshold"] == 3.0 and d["speed"] >= d["threshold"]
            assert math.isclose(d["speed"], max(d["post_speed"], d["approach_speed"]), abs_tol=1e-5)
            if d["method"] == "contact":
                axis, rel = d["pre_axis"], d["pre_relative_velocity"]
                assert all(math.isfinite(x) for x in axis + rel)
                assert math.isclose(d["approach_speed"], max(0.0, sum(a*b for a,b in zip(axis,rel))), abs_tol=1e-5)
            elif d["method"] == "burst":
                assert not d["direct"] and d["source"] in bursts
            else:
                raise AssertionError(d)
            assert (d["source"] == -1 if d["direct"] else d["source"] in hits)
            verified_barrels.add(d["target"])
        elif e == "barrel_burst":
            assert d["target"] in hits and d["target"] not in bursts and d["fragments"] == 3
            if requires_barrel_proof: assert d["target"] in verified_barrels
            assert d["prop_impulses"] >= 0 and d["tire_impulses"] >= 0
            assert all(math.isfinite(x) for x in d["position"])
            bursts.add(d["target"])
        elif e == "region_hazard":
            assert d["map"] == active_map and d["tire"] not in regional_hazards
            regional_hazards.add(d["tire"])
        elif e == "region_drag":
            assert d["map"] == active_map and d["tire"] not in regional_drag and d["drag"] > 0
            regional_drag.add(d["tire"])
        elif e == "storm_sample":
            assert 0 <= d["recycled"] <= d["released"] <= expected
            assert 0 <= d["active"] <= d["released"] <= expected
            assert 0 <= d["reached_field"] <= d["released"]
            assert 0 <= d["moving"] <= d["active"]
            assert d["hits"] == len(hits) and d["score"] == subtotal and d["chains"] == chain
        elif e == "storm_supported_rest":
            assert rest_policy != "legacy", "legacy comparison unexpectedly used supported rest"
            assert rest_witness is None, "duplicate supported rest witness for one release"
            assert math.isfinite(d["global_quiet_s"]) and d["global_quiet_s"] >= 5.0 - 1e-6
            assert d["pose_hold_s"] == 5.0
            assert 0 <= d["supported_quiet_bodies"] <= d["active_witnesses"]
            assert 0 <= d["active_tires"] <= expected
            rest_witness = d
        elif e == "preview_results":
            if rest_policy == "supported":
                assert rest_witness is not None, "preview finished without supported physical rest witness"
            assert preview and d["released"] == expected == 5
            assert d["points"] == subtotal and d["hits"] == len(hits)
            if requires_barrel_proof: assert verified_barrels == bursts
        elif e == "storm_results":
            if rest_policy != "any":
                assert d["motion_at_finish"] == 0 and d["finish_reason"] in ("SETTLED", "OUT OF MAP"), "non-natural storm terminal"
                if rest_policy == "supported":
                    assert rest_witness is not None, "storm finished without supported physical rest witness"
            assert not preview and d["released"] == expected == released
            assert d["objects"] == objects and d["budget"] == budget and d["hits"] == len(hits)
            assert d["base"] == subtotal and d["chains"] == chain
            assert d["max_chain"] == max(hits.values(), default=0)
            coverage = len(hits) / objects
            cm = 3.0 if coverage >= 0.9 else (1.5 if coverage >= 0.75 else 1.0)
            efficiency = 1.0 + 0.5 * (1.0 - budget / 100)
            assert math.isclose(d["coverage"], coverage)
            assert d["coverage_multiplier"] == cm and math.isclose(d["efficiency"], efficiency)
            assert d["score"] == math.floor(subtotal * cm * efficiency + 0.5) + d["style"]
            assert d["peak_active"] <= expected and d["fragments"] == len(fractures) * 2 + len(bursts) * 3
            if "map" in d:
                assert d["map"] == active_map and d["barrels_burst"] == len(bursts)
                if requires_barrel_proof: assert verified_barrels == bursts
                assert d["region_contacts"] == len(regional_hazards) and d["drag_contacts"] == len(regional_drag)
                assert d["record_saved"] and d["best_score"] >= d["score"]
            results.append({"pattern": pattern, **d})
    assert results, "no completed storm"
    return {"records": seq, "events": counts, "results": results}

if __name__ == "__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("trace", type=Path)
    parser.add_argument("--rest-policy", choices=["any","supported","legacy"], default="any")
    args=parser.parse_args()
    print(json.dumps(validate(args.trace, args.rest_policy), indent=2))
    print("All Avalanche release, finite-state, one-hit, causal chain and scoring invariants passed.")
