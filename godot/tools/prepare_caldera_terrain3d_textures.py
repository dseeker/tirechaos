#!/usr/bin/env python3
"""Pack our existing credited CC0 terrain scans for the pinned native plugin.
Albedo alpha neutral height, normal alpha measured roughness. No displacement.
Run from any directory; Pillow is the only dependency.
"""
from pathlib import Path
from PIL import Image

root = Path(__file__).resolve().parents[1]
src = root / "assets/terrain"
dst = root / "assets/elevation/caldera/terrain3d"
dst.mkdir(parents=True, exist_ok=True)
for label, name in [
    ("cover", "rock_ground"),
    ("cliff", "caldera_dark_rock"),
    ("scree", "rocks_ground_01"),
]:
    def load(channel, mode):
        return Image.open(src / f"{name}_{channel}.jpg").convert(mode).resize(
            (512, 512), Image.Resampling.LANCZOS
        )
    a = load("albedo", "RGB")
    n = load("normal", "RGB")
    a.putalpha(128)
    n.putalpha(load("roughness", "L"))
    a.save(dst / f"{label}_albedo_height.png")
    n.save(dst / f"{label}_normal_roughness.png")
