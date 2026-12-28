#!/usr/bin/env python3
"""Verify actual legal short source-area headless parity. No rendered claim."""
import json
import sys
from pathlib import Path


def load(path):
    text = Path(path).read_text()
    assert "SCRIPT ERROR" not in text and "SHADER ERROR" not in text
    lines = [line for line in text.splitlines() if line.startswith("OPEN GRASS RESULT ")]
    assert len(lines) == 1
    data = json.loads(lines[0].removeprefix("OPEN GRASS RESULT "))
    assert data["fails"] == 0
    return data


baseline, candidate = map(load, sys.argv[1:3])
assert baseline["short_local"] and candidate["short_local"]
assert baseline["natural_source_expected"] and candidate["natural_source_expected"]
assert not baseline["natural_expected"] and not candidate["natural_expected"]
assert candidate["source_area_expected"] and candidate["source"]["source_area_transition_active"]
for key in ("route", "trace", "cpu_root_witnesses", "rgba_atlas_sha256", "page_index_sha256", "contact_ticks"):
    assert baseline[key] == candidate[key], key
assert len(candidate["trace"]) == 36 and len(candidate["cpu_root_witnesses"]) == 4
for k in ("contacts", "stamps", "airborne_writes"):
    assert baseline["source"]["trail"][k] == candidate["source"]["trail"][k], k
assert candidate["source"]["trail"]["contacts"] == 336
assert candidate["source"]["trail"]["stamps"] == 323
assert candidate["source"]["trail"]["airborne_writes"] == candidate["unexpected_stamps"] == 0
assert candidate["near_add_delta"] == candidate["near_remove_delta"] == 0
assert all(s["ecology"]["blocked_near"] == 0 for s in candidate["samples"])
for k in ("point", "stored", "tick", "time", "velocity"):
    assert baseline["mark"][k] == candidate["mark"][k], k
pause = candidate["mark"]["pause_clock_witness"]
assert pause["global_frames"] >= 64 and pause["tire_pose_unchanged"]
w = candidate["source_area_witness"]
assert w["source_alpha_verified"] and w["safe"] and w["original_close_root_rank_count"] == 23949
assert all(abs(r["old_planar_width_area"] - r["normalized_area"]) < 1e-5 for r in w["profiles"])
assert all(r["candidate_visible_rank_count"] == r["original_visible_rank_count"] and
           r["new_normalized_area"] >= r["old_normalized_area"] for r in w["radial_area_rows"])
assert w["radial_area_rows"][0]["old_normalized_area"] == w["radial_area_rows"][0]["new_normalized_area"]
assert w["radial_area_rows"][-1]["new_normalized_area"] == 0
print("PASS: actual 36 solver rows, four CPU root cohorts, full pressure bytes, pause and source area normalization. No rendered claim.")
