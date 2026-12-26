#!/usr/bin/env python3
"""Summarize only actual paired PNG frames from the native Swiss scene."""
import hashlib
import json
from pathlib import Path
import sys
from PIL import Image, ImageChops, ImageDraw, ImageStat

SITE_LABELS = [
    "01-summit-east-valley",
    "02-southwest-rock-snowline",
    "03-bergwinkel-valley",
    "04-north-forest-valley",
    "05-near-ground-contact",
]

def run(out):
    frames = out / "frames"
    files = sorted(frames.glob("*.png"))
    assert len(files) == 10, f"Expected ten actual frames, got {len(files)}"
    paired = []
    width, height = 640, 360
    board = Image.new("RGB", (width * 2, (height + 28) * 5 + 60), (25, 30, 35))
    draw = ImageDraw.Draw(board)
    draw.text((12, 9), "TIRE CHAOS | Swiss orthophoto macro review", fill=(230, 235, 239))
    draw.text((12, 28), "Native software Compatibility, not WebGL or Forward+ GPU proof | same actual scene and camera", fill=(210, 216, 223))
    for index, site in enumerate(SITE_LABELS):
        paths = [frames / f"{site}-{state}.png" for state in ("before", "after")]
        originals = [Image.open(path).convert("RGB") for path in paths]
        assert originals[0].size == originals[1].size
        assert originals[0].size[0] >= 1280 and originals[0].size[1] >= 720, originals[0].size
        diff = ImageChops.difference(*originals)
        assert len(diff.getbands()) == 3
        stat = ImageStat.Stat(diff)
        max_channel = ImageChops.lighter(ImageChops.lighter(*diff.split()[:2]), diff.split()[2])
        changed = sum(max_channel.histogram()[1:])
        pixels = originals[0].width * originals[0].height
        row = {
            "site": site,
            "pixels": pixels,
            "dimensions": list(originals[0].size),
            "mean_absolute_rgb_difference_0_255": sum(stat.mean) / 3.,
            "changed_pixel_fraction": changed / pixels,
            "frames": [{"file": p.name, "sha256": hashlib.sha256(p.read_bytes()).hexdigest()} for p in paths]
        }
        paired.append(row)
        top = 60 + index * (height + 28)
        for column, state in enumerate(("before", "after")):
            draw.text((column * width + 10, top + 5), f"{site} | {state}", fill=(235, 239, 245))
            frame = originals[column].copy()
            frame.thumbnail((width, height), Image.Resampling.LANCZOS)
            board.paste(frame, (column * width + (width - frame.width) // 2, top + 28))
    # Pixel changes confirm material switch distinguishes some actual renders,
    # not subjective realism acceptance, exact photo-only causation, or fps.
    assert any(row["mean_absolute_rgb_difference_0_255"] > .05 for row in paired), "All pairs visually unchanged"
    board.save(out / "matched-review-board.jpg", quality=94, subsampling=0)
    manifest = {
        "context": (out / "review-context.txt").read_text(),
        "native_gl_adapter": (out / "logs/glxinfo.log").read_text(),
        "pairs": paired,
        "limitations": "Actual game-stage frames at fixed cameras. Software native Compatibility, not WebGL or Forward+ GPU. Pixel change is not subjective realism acceptance; animated environmental effects may also contribute."
    }
    (out / "frame-manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(json.dumps(manifest["pairs"], indent=2))

if __name__ == "__main__":
    run(Path(sys.argv[1]))
