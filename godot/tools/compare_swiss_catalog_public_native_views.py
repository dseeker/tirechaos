#!/usr/bin/env python3
"""Validate actual full public 2m native source views, three arms, fixed camera.
No renderer invocation or quality inference. Actual images are never edited;
contact sheet is a separate exact-pixel atlas. Source-only until real captures.
"""
import argparse
import hashlib
import json
from pathlib import Path
from PIL import Image, ImageChops, ImageStat

ARMS = ("stock", "active", "negative")
LABELS = {"ready": ("ready-wide", "ready-close"), "impact": ("real-hit", "real-hit-plus15")}
MATCHED = ("source_id", "source_position_xz", "source_category", "source_mass", "recipe", "source_hashes", "eye", "look", "fov", "renderer", "adapter", "width", "height")

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def load(folder, arm, label):
    path = folder / f"7615-{arm}-{label}.png"
    row = json.loads(path.with_name(path.name + ".json").read_text())
    with Image.open(path) as raw:
        image = raw.convert("RGB")
    assert row["arm"] == arm and row["active"] == (arm == "active"), (path, "wrong arm")
    assert row["label"] == label and row["source_id"] == "SWISS-TARGET-7615" and row["recipe"] == "ski_rack", (path, "wrong source or pose")
    assert image.size == (1280, 720) == (row["width"], row["height"]), path
    assert sha(path) == row["image_sha256"], (path, "wrong PNG bytes")
    assert row["physical_pose_unchanged"] and row["before"] == row["after"], (path, "capture changed physics")
    assert all(row["source_hashes"].values()), (path, "missing actual source hash")
    assert any("detail_" in k and k.endswith(".bin") for k in row["source_hashes"]), (path, "no actual 2m survey source hash")
    pose = row["before"]
    assert pose["target"]["id"] == row["source_id"] and pose["fine"] and pose["precise"], (path, "not resident same source object")
    if label.startswith("real-hit"):
        evidence = pose["hits"].get(row["source_id"], {})
        assert pose["state"] == "RUNNING" and evidence.get("evidence_ns", 0) > 0, (path, "not a true credited hit capture")
    else:
        assert pose["state"] == "READY" and pose["target"]["frozen"] and pose["tire"]["frozen"], (path, "not actual frozen READY")
    return row, image

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    for arm in ARMS:
        ap.add_argument("--" + arm, type=Path, required=True)
    ap.add_argument("--phase", choices=LABELS, required=True)
    ap.add_argument("--out", type=Path, required=True)
    args = ap.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    rows = []
    errors = []
    for label in LABELS[args.phase]:
        pairs = {arm: load(getattr(args, arm), arm, label) for arm in ARMS}
        stock, active, negative = [pairs[k][0] for k in ARMS]
        matched = all(stock[k] == active[k] == negative[k] for k in MATCHED)
        physics_rollback_exact = stock["before"] == negative["before"]
        actual_distinct = stock["before"]["target"]["geometry_signature"] != active["before"]["target"]["geometry_signature"]
        if not matched:
            errors.append({"label": label, "unmatched_fields": [k for k in MATCHED if not (stock[k] == active[k] == negative[k])]})
        if not physics_rollback_exact:
            errors.append({"label": label, "stock_negative_pose_diff": [k for k in stock["before"] if stock["before"][k] != negative["before"][k]]})
        if not actual_distinct:
            errors.append({"label": label, "error": "no actual source collider geometry contrast"})
        images = [pairs[k][1] for k in ARMS]
        atlas = Image.new("RGB", (1280 * 3, 720))
        for i, image in enumerate(images):
            atlas.paste(image, (1280*i, 0))
        output = args.out / f"7615-{label}-stock-active-negative.png"
        atlas.save(output)
        rows.append({"label": label, "arm_order": list(ARMS), "source_camera_match": matched, "stock_negative_physics_exact": physics_rollback_exact, "target_geometry_distinct": actual_distinct, "source_pose_rows": {k: pairs[k][0] for k in ARMS}, "stock_active_mean_rgb_difference_not_quality_score": ImageStat.Stat(ImageChops.difference(images[0], images[1])).mean, "stock_negative_mean_rgb_difference_not_quality_score": ImageStat.Stat(ImageChops.difference(images[0], images[2])).mean, "contact_sheet_sha256": sha(output), "manual_visual_review_required": True})
    data = {"phase": args.phase, "fixture": "actual complete native public Swiss stage source views; no photoreal or performance claim", "comparison_errors": errors, "pairs": rows}
    (args.out / f"7615-native-{args.phase}-comparison.json").write_text(json.dumps(data, indent=2) + "\n")
    if errors:
        raise SystemExit(1)

if __name__ == "__main__":
    main()
