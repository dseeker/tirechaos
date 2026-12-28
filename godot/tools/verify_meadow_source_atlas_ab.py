#!/usr/bin/env python3
"""Verify two actual source/binding QA logs. Not a framebuffer or GPU test."""
import json
import sys
from pathlib import Path


def read_log(path):
    text = Path(path).read_text()
    assert "SCRIPT ERROR" not in text and "SHADER ERROR" not in text
    lines = [line for line in text.splitlines() if line.startswith("MEADOW ACTUAL SOURCE ATLAS ")]
    assert len(lines) == 1
    data = json.loads(lines[0].split("MEADOW ACTUAL SOURCE ATLAS ", 1)[1])
    assert data["pass"]
    return data


on, off = map(read_log, sys.argv[1:3])
assert on["enabled"] and not off["enabled"]
assert on["rows"] == off["rows"] and on["atlas_integrity"] == off["atlas_integrity"]
assert len(on["actual_bindings"]) == len(off["actual_bindings"]) == 24
for a, b in zip(on["actual_bindings"], off["actual_bindings"]):
    for key in ("owner", "geometry_sha", "original_alpha", "shader"):
        assert a[key] == b[key], (key, a, b)
    assert a["pass"] and b["pass"] and not b["active"]
    assert a["active"] == (a["owner"] != "unchanged_herb")
    assert a["padded_rgb"] if a["active"] else not a["padded_rgb"]
assert all(r["hash_verified"] and r["alpha_changes"] == r["valid_rgb_changes"] == 0 for r in on["atlas_integrity"])
assert all(r["alpha_exact"] and r["non_dark_rgb_differences"] == r["dark_padded_samples"] == 0 for r in on["rows"])
print("PASS: actual 24 material bindings/mesh hashes and original alpha paths; source UV and atlas integrity exact. No rendered GPU claim.")
