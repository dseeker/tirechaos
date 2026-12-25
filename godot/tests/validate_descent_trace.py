#!/usr/bin/env python3
"""Validate actual Descent JSONL, including score conservation across attempts."""
import argparse
import collections
import json
import math
import sys

def validate(path, require_launch=True, require_impact=True, require_hero_return=False, require_unlocks=False, require_aerial=False):
    events = [json.loads(line) for line in open(path, encoding="utf-8") if line.strip()]
    assert events[0]["event"] == "session_start"
    assert events[-1]["event"] == "session_end", "trace was not closed"
    previous_time = -1
    previous_tick = -1
    scores = 0
    unlocked = set()
    unlock_order = []
    shots = []
    launch_count = 0
    stage = None
    seen = set()
    counts = collections.Counter()
    for seq, row in enumerate(events, 1):
        assert row["seq"] == seq
        assert row["monotonic_usec"] >= previous_time
        assert row["physics_tick"] >= previous_tick
        previous_time = row["monotonic_usec"]
        previous_tick = row["physics_tick"]
        e, d = row["event"], row["data"]
        counts[e] += 1
        if e == "camera_cut": shots.append(d["shot"])
        if e == "stage_loaded":
            stage = int(d["biome"])
            seen = set()
            scores = 0
        elif e == "launch":
            assert d["stage"] == stage
            assert 0 <= d["shots_left"] < 5
            launch_count += 1
        elif e == "score":
            assert d["target"] not in seen, d
            assert d["target"].startswith(f"B{stage}-"), d
            seen.add(d["target"])
            assert 1.0 <= d["multiplier"] <= 5.0
            assert d["points"] == int(d["base"] * d["multiplier"]) + (0 if d["direct"] else 100)
            scores += d["points"]
            assert d["score"] == scores
        elif e == "wildlife_aerial_contact":
            assert d["target"] in seen, d
            assert d["target"].startswith(f"B{stage}-BIRD-"), d
            assert 0.0 <= d["separation"] <= d["envelope"] + 1e-5, d
            assert d["relative_speed"] > 0 and d["impulse_ns"] > 0, d
            assert all(math.isfinite(x) for x in d["bird_velocity"] + d["position"]), d
        elif e == "wildlife_momentum":
            assert d["target"] in seen, d
            mt,ma=d["tire_mass"],d["animal_mass"]
            vi,ui,vf,uf,j,n=(d[k] for k in ("tire_before","animal_before","tire_after","animal_after","impulse","normal"))
            assert mt>0 and ma>0 and abs(math.hypot(*n)-1)<1e-5, d
            assert all(math.isfinite(x) for v in (vi,ui,vf,uf,j,n) for x in v), d
            assert math.hypot(*(mt*(b-a)+c for a,b,c in zip(vi,vf,j)))<0.005, d
            assert math.hypot(*(ma*(b-a)-c for a,b,c in zip(ui,uf,j)))<0.005, d
            assert d["energy_after_j"]<=d["energy_before_j"]+0.01 and d["closing_speed"]>=0, d
            assert d["ragdoll_momentum_error"]<0.03, d
        elif e == "wildlife_orbit_enter":
            assert d["target"] in seen and d["factor"]==0.3 and abs(d["duration_real_s"]-4.0)<0.001, d
        elif e == "wildlife_orbit_exit":
            assert 0<=d["duration_real_s"]<=4.001, d
            if d.get("reason")!="run_ended": assert abs(d["duration_real_s"]-4.0)<0.001, d
        elif e == "tire_surface_transfer":
            assert 0.0 <= d["soil_peak"] <= 1 and 0.0 <= d["snow_peak"] <= 1 and d["contact_samples"] > 0, d
        elif e == "tire_deformation":
            assert d["contacts"] >= 0 and d["normal_impulse_ns"] >= 0 and d["normal_delta_v_mps"] >= 0, d
            assert 0.0 <= d["squash"] <= 0.34001 and 0.0 <= d["stretch"] <= 0.06501, d
            assert all(math.isfinite(x) for x in d["patch_a"] + d["patch_b"] + d["point_a"] + d["point_b"] + d["registration"]), d
            for key in ("patch_a", "patch_b"):
                assert math.isclose(sum(x*x for x in d[key][:3]), 1.0, rel_tol=1e-3)
                assert -0.06501 <= d[key][3] <= 0.34001, d
            assert math.sqrt(sum(x*x for x in d["registration"])) <= 0.305, d
        elif e == "tire_track":
            assert d["surface"] in {"GRASS","DIRT","POWDER","ICE","BASALT"}, d
            assert 0.0 < d["strength"] <= 1.0 and d["count"] > 0, d
            assert math.isfinite(d["impact_impulse"]) and d["impact_impulse"] >= 0, d
            assert math.isfinite(d["width"]) and d["width"] > 0, d
        elif e == "audio_cue":
            assert d["cue"] in {"wood","metal","stone","water","wing","landing","cow_moo","sheep_bleat"}, d
            assert math.isfinite(d["speed"]) and d["speed"] >= 0, d
        elif e == "impact_metrics":
            assert all(math.isfinite(d[k]) and d[k] >= 0 for k in ("speed_kmh", "impulse_ns", "estimated_force_kn")), d
            assert math.isclose(d["estimated_force_kn"], d["impulse_ns"]*events[0]["data"]["physics_hz"]/1000.0, rel_tol=1e-5, abs_tol=1e-5), d
        elif e == "tire_unlocked":
            assert d["index"] not in unlocked, d
            assert d["cleared_stage"] == stage, d
            unlocked.add(d["index"])
            unlock_order.append(d["index"])
        elif e == "stage_rating":
            assert d["stage"] == stage and 1 <= d["stars"] <= 3
            third = d.get("mission_complete", d["shots_left"] >= 3)
            expected = (3 if third else 2) if d["stage_score"] >= math.ceil(d["target"] * 1.15) else 1
            assert d["stars"] == expected and d["stage_score"] >= d["target"], d
        elif e == "sticky_pickup":
            assert 0 < d["added_kg"] <= 3.4 and 0 < d["loaded_kg"] <= 18.0
            assert math.isclose(d["tire_mass_kg"], d.get("base_mass_kg",25)+d["loaded_kg"], rel_tol=1e-5), d
        elif e == "rocket_boost":
            assert d["clearance"] >= 0.72 and d["fuel_left"] == 0 and d["impulse_ns"] > 0, d
        elif e == "spring_rebound":
            assert d["delta_v"] > 0 and d["impulse_ns"] > 0 and d["count"] > 0, d
        elif e == "wood_ignited":
            assert d["burn_seconds"] == 2.5
        elif e == "style_bonus":
            scores += d["points"]
            assert d["score"] == scores
        elif e == "sample":
            assert d["score"] == scores
            assert all(math.isfinite(x) for x in d["position"] + d["velocity"])
            assert d["time"] >= 0 and d["distance"] >= 0
        elif e == "run_complete":
            if "track_count" in d: assert d["track_count"] >= 0 and 0 <= d["track_peak"] <= 1, d
            if "deformation_peak_squash" in d: assert 0 <= d["deformation_peak_squash"] <= 0.34001 and 0 <= d["deformation_peak_stretch"] <= 0.06501, d
            if d["reason"] == "OUT OF MAP": assert d["bonus"] == 0, d
            scores += d["bonus"]
            assert scores == d["stage_score"]
    if require_launch:
        assert launch_count > 0
    if require_impact:
        assert counts["score"] > 0 and counts["slow_motion_enter"] > 0
    hero_returns = sum(a == 5 and b == 1 for a, b in zip(shots, shots[1:]))
    if require_hero_return:
        assert hero_returns > 0, "no hero-to-chase transition"
    if require_unlocks:
        assert unlock_order == [4,1,2,6,3,5,7,8,9], unlock_order
    if require_aerial:
        assert counts["wildlife_aerial_contact"] > 0 and counts["audio_cue"] > 0, counts
    print(json.dumps({"records": len(events), "launches": launch_count, "hero_to_chase": hero_returns, "unlock_order": unlock_order, "events": counts}, indent=2))
    print("All sequence, monotonicity, uniqueness, finite state and score-conservation invariants passed.")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("path")
    parser.add_argument("--allow-no-impacts", action="store_true", help="control-only session")
    parser.add_argument("--allow-empty-session", action="store_true", help="preview-only or scene-resume session")
    parser.add_argument("--require-hero-return", action="store_true")
    parser.add_argument("--require-unlocks", action="store_true")
    parser.add_argument("--require-aerial", action="store_true")
    args = parser.parse_args()
    validate(args.path, not args.allow_empty_session, not (args.allow_no_impacts or args.allow_empty_session), args.require_hero_return, args.require_unlocks,args.require_aerial)
