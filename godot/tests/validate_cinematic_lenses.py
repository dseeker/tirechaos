#!/usr/bin/env python3
"""Check measured physical lens states in actual camera and gameplay traces."""
import argparse
import collections
import json
import math
from validate_descent_trace import validate

def lens_trace(path, require_profiles=False):
    validate(path, require_launch=True, require_impact=False)
    profiles = collections.Counter()
    max_ev_error = 0.0
    max_fov_error = 0.0
    widest = 80.0
    longest = 0.0
    orbit_focus_errors = []
    previous_clock = None
    for row in map(json.loads, open(path, encoding="utf-8")):
        name, data = row["event"], row["data"]
        if name in {"stage_loaded", "launch"}:
            previous_clock = None
        if name not in {"camera_cut", "sample"} or "lens" not in data:
            continue
        lens = data["lens"]
        profile = lens["profile"]
        profiles[profile] += 1
        values = {k: v for k, v in lens.items() if isinstance(v, (int, float))}
        assert all(math.isfinite(x) for x in values.values()), lens
        mm, fstop = lens["focal_mm"], lens["aperture_f"]
        assert 23.99 <= mm <= 80.01 and 1.99 <= fstop <= 16.01, lens
        assert lens["focus_m"] >= .24 and lens["target_focus_m"] >= .24, lens
        assert lens["subject_depth_m"] >= .24, lens
        assert lens["estimated_dof_near_m"] > 0, lens
        assert lens["estimated_dof_far_m"] == -1 or lens["estimated_dof_far_m"] >= lens["estimated_dof_near_m"], lens
        assert lens["shutter_inverse_s"] > 0 and lens["iso"] > 0, lens
        if lens["deep"]:
            assert 24 <= lens["target_focal_mm"] <= 35, lens
        elif profile.endswith("DETAIL"):
            assert 50 <= lens["target_focal_mm"] <= 80, lens
        calculated_fov = math.degrees(2 * math.atan(12 / mm))
        ev = math.log2(fstop ** 2 * lens["shutter_inverse_s"] * 100 / lens["iso"])
        ev_error = abs(ev - lens["stage_ev100"])
        fov_error = abs(calculated_fov - lens["fov"])
        max_ev_error = max(max_ev_error, ev_error)
        max_fov_error = max(max_fov_error, fov_error)
        assert fov_error < .005 and ev_error < .0003, lens
        if name == "camera_cut":
            assert abs(data["fov"] - lens["fov"]) < .005, lens
        # The real-time clock is reset by a stage/retry; never advance it
        # from score or replay events, nor tie its steps to Engine.time_scale.
        if previous_clock is not None:
            assert lens["real_clock"] >= previous_clock - .0001, lens
        previous_clock = lens["real_clock"]
        if profile == "WILDLIFE_ORBIT_DETAIL" and mm >= 49.0:
            orbit_focus_errors.append(abs(lens["focus_m"] - lens["target_focus_m"]) / lens["target_focus_m"])
        widest = min(widest, mm)
        longest = max(longest, mm)
    assert profiles, "no physical lens telemetry"
    if require_profiles:
        assert all(profiles[p] for p in ("LAUNCH_WIDE", "DRONE_WIDE", "WATER_DETAIL", "WILDLIFE_ORBIT_DETAIL", "CHASE_WIDE")), profiles
        assert longest >= 65 and widest <= 24.01
        assert orbit_focus_errors and sum(x < .28 for x in orbit_focus_errors) >= .9 * len(orbit_focus_errors)
    print(json.dumps({"profiles": profiles, "focal_range_mm": [widest, longest],
                      "max_ev_error_stops": max_ev_error, "max_fov_error_deg": max_fov_error,
                      "orbit_focus_samples": len(orbit_focus_errors),
                      "max_orbit_focus_error": max(orbit_focus_errors, default=0)}, indent=2))
    print("Physical lens, focus, exposure, field-of-view and real-time clock invariants passed.")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("path")
    parser.add_argument("--require-profiles", action="store_true")
    args = parser.parse_args()
    lens_trace(args.path, args.require_profiles)
