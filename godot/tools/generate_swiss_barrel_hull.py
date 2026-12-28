"""Regenerate exact reviewed barrel topology; SciPy 1.17.0, offline only."""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
from scipy.spatial import ConvexHull

ASSET_SHA = "45932a0b1491afb76d6d5cbf760ae86c1ee230558cf219a1e6d7495fd61caa18"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("vertex_log", type=Path)
    parser.add_argument("--asset", type=Path, default=Path("assets/models/barrel.glb"))
    parser.add_argument("--output", type=Path,
                        default=Path("scripts/swiss/swiss_barrel_hull_data.gd"))
    args = parser.parse_args()
    if hashlib.sha256(args.asset.read_bytes()).hexdigest() != ASSET_SHA:
        raise SystemExit("Source asset differs from the reviewed CC0 mesh")
    prefix = "BARREL_VERTICES "
    record = next(line[len(prefix):] for line in args.vertex_log.read_text().splitlines()
                  if line.startswith(prefix))
    pts = np.array(json.loads(record), dtype=np.float64)
    if pts.shape != (749, 3) or not np.isfinite(pts).all():
        raise SystemExit("Unexpected imported exact vertex set")
    hull = ConvexHull(pts)
    if len(hull.vertices) != 156 or len(hull.simplices) != 308:
        raise SystemExit("Unexpected source convex topology")
    if np.max(pts @ hull.equations[:, :3].T + hull.equations[:, 3]) > 1e-10:
        raise SystemExit("Convex hull does not contain every source vertex")
    lookup = {int(source_index): hull_index
              for hull_index, source_index in enumerate(hull.vertices)}
    triangles = []
    for face, equation in zip(hull.simplices, hull.equations):
        a, b, c = map(int, face)
        if np.dot(np.cross(pts[b] - pts[a], pts[c] - pts[a]), equation[:3]) < 0:
            b, c = c, b
        triangles.extend([lookup[a], lookup[b], lookup[c]])
    rows = [
        "extends RefCounted",
        "## Generated exact convex point topology from the existing imported CC0 Barrel03 mesh.",
        f"## Source GLB SHA256: {ASSET_SHA}",
        "## Godot source get_faces() float positions -> SciPy 1.17.0 (Qhull), outward faces.",
        "const VERTICES:=[",
    ]
    for q in pts[hull.vertices]:
        rows.append("\tVector3(" + ",".join(format(float(v), ".17g") for v in q) + "),")
    rows += ["]", "const TRIANGLES:=["]
    for i in range(0, len(triangles), 18):
        rows.append("\t" + ",".join(map(str, triangles[i:i + 18])) + ",")
    rows += ["]", ""]
    args.output.write_text("\n".join(rows))


if __name__ == "__main__":
    main()
