#!/usr/bin/env python3
"""Verify actual matched READY source-tile captures before manual visual review.
Never calls renderer, modifies source PNGs or treats a pixel difference as realism.
"""
import argparse
import hashlib
import json
from pathlib import Path
from PIL import Image, ImageChops, ImageStat

SITES = ("5719", "7615", "6074")
MATCHED = ("source_id", "source_position_xz", "source_category", "source_mass", "recipe", "source_hashes", "eye", "look", "fov", "renderer", "adapter", "width", "height")

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def load(folder, site, active):
    label = "active" if active else "stock"
    path = folder / f"{site}-{label}-ready.png"
    row = json.loads(path.with_name(path.name + ".json").read_text())
    with Image.open(path) as src:
        image = src.convert("RGB")
    assert row["active"] == active, (path, "incorrect arm")
    assert image.size == (1280, 720) == (row["width"], row["height"]), path
    assert sha(path) == row["image_sha256"], (path, "image bytes mismatch")
    assert row["physical_pose_unchanged"] and row["before"] == row["after"], (path, "physics mutated by capture")
    assert all(row["source_hashes"].values()), (path, "missing source hash")
    assert row["before"]["id"] == row["source_id"] == "SWISS-TARGET-" + site
    return row, image

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--stock", type=Path, required=True)
    ap.add_argument("--active", type=Path, required=True)
    ap.add_argument("--out", type=Path, required=True)
    ap.add_argument("--site", choices=SITES, action="append")
    args = ap.parse_args()
    rows = []
    for site in args.site or SITES:
        stock, a = load(args.stock, site, False)
        active, b = load(args.active, site, True)
        assert all(stock[k] == active[k] for k in MATCHED), (site, "unmatched camera/source/renderer")
        assert stock["before"]["geometry_signature"] != active["before"]["geometry_signature"], (site, "no actual geometry contrast")
        diff = ImageChops.difference(a, b)
        board = Image.new("RGB", (2560, 720))
        board.paste(a, (0, 0)); board.paste(b, (1280, 0))
        args.out.mkdir(parents=True, exist_ok=True)
        contact = args.out / f"{site}-stock-left-active-right.png"
        board.save(contact)
        rows.append({"site": site, "recipe": stock["recipe"], "stock_image_sha256": stock["image_sha256"], "active_image_sha256": active["image_sha256"], "source_hashes": stock["source_hashes"], "camera_eye": stock["eye"], "camera_look": stock["look"], "physical_vfov": stock["fov"], "stock_physics": stock["before"], "active_physics": active["before"], "mean_absolute_rgb_difference_not_quality_score": ImageStat.Stat(diff).mean, "contact_sheet_sha256": sha(contact), "manual_visual_review_required": True})
    (args.out / "actual-matched-ready-comparison.json").write_text(json.dumps({"capture_kind": "actual compact source tile READY only; no gameplay or full-stage visual claim", "pairs": rows}, indent=2) + "\n")

if __name__ == "__main__":
    main()
