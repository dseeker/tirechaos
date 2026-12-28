#!/usr/bin/env python3
"""Verify ordered actual-source packet and overlap logs; not GPU proof."""
import json
import sys
from pathlib import Path


def load(path, prefix):
    text = Path(path).read_text()
    assert "SCRIPT ERROR" not in text and "SHADER ERROR" not in text
    lines = [line for line in text.splitlines() if line.startswith(prefix)]
    assert len(lines) == 1
    return json.loads(lines[0].removeprefix(prefix))


final = load(sys.argv[1], "SWISS STABLE GRASS PREFIX SOURCE ")
original, default, negative = (
    load(path, "SWISS ORIGINAL ORDERED SOURCE PACKETS ") for path in sys.argv[2:5]
)
assert final["pass"] and final["native_strict"] and final["low_exact_fallback"]
assert len(original) == 24 and original == default == negative
native = [r for r in final["density"] if not r["web_profile"]]
low = [r for r in final["density"] if r["web_profile"]]
assert len(native) == len(low) == 24
assert all(a["center"] == b["center"] and a["sha"] == b["old_packet_sha"] for a, b in zip(original, native))
assert all(r["old_packet_sha"] == r["new_packet_sha"] for r in low)
assert all(r["old"][k] <= r["new"][k] for r in native for k in ("12", "22", "32", "37"))
assert all(r["same12"]["lost"] == r["same12"]["gained"] == r["same12"]["changed"] == 0 for r in native)
assert all(r["same22"]["lost"] == r["same22"]["changed"] == 0 for r in native)
for r in final["rows"]:
    if r["web_profile"]:
        assert r["old12"] == r["new12"] and r["old22"] == r["new22"]
    else:
        assert r["old12"] == r["new12"]
        assert r["new22"]["lost"] == r["new22"]["gained"] == r["new22"]["changed"] == 0
print("PASS: original/default/negative ordered source packets, native shared12/22 and density, exact low fallback. No render/game claim.")
