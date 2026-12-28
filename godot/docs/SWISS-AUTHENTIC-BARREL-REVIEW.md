# Swiss authentic barrel resource review (default off)

Independent candidate against public v0.4.3 exact
`6ec0c924093cedbd232500f708386eab801c0448`.
Enable with `--swiss-authentic-barrel-review`; explicit
`--no-swiss-authentic-barrel-review` wins. Not currently in public feature menu.

## Problem and source
Swiss geographic field currently represents `resort_barrel` with a red
BoxMesh/BoxShape, not a barrel. Existing project already has
[Poly Haven Barrel 03](https://polyhaven.com/a/barrel_03), Serhii Khromov,
CC0 (see `godot/assets/ASSET-SOURCES.md`): original optimized GLB and
albedo/normal/metallic/roughness texture maps are unchanged. Existing
compact, Industrial and Avalanche scenes use this source. No downloads or
new copyrighted assets.

The imported source is one identity-transform mesh, 1473 triangles, bounds
0.633943 × 0.930474 × 0.638600 m. Use its actual convex hull, not a cylinder
or generic scaled box. Existing Godot cleaned hull omitted small extrema
(max .00012961m in sampled direction); derive exact topology from all 749
unique actual Godot-imported positions with SciPy 1.17.0/Qhull. 156 exact
hull points, 308 outward triangular faces. Runtime verifies every imported
source position is within 2 micrometers of all hull planes, otherwise
falls back. Stable source topology hash SHA256:
`f32e280bce5142c9541dbe3b1c77594bf5f6f3ad25cfaec3d410124ff33e6c9b`.
All 96 sampled actual source/hull support directions agree exactly.

Offline reproducibility (no Python/SciPy dependency on runtime):
```sh
godot --headless --path . --script res://tools/export_swiss_barrel_vertices.gd > barrel-vertices.log
python tools/generate_swiss_barrel_hull.py barrel-vertices.log
```
The exact generated file was reproduced byte-for-byte from a fresh Godot
4.8 headless source export. The generator verifies the original asset SHA256
`45932a0b1491afb76d6d5cbf760ae86c1ee230558cf219a1e6d7495fd61caa18`.

## Physical seat
Apply only to original fallback `resort_barrel` bodies after earlier
optional recipes. Production registry, ID, category, original finite mass,
score, CCD, friction/bounce, collision layers and masks, freeze/streaming
lifecycle and claim logic unchanged. The asset remains uniformly scaled,
terrain-normal aligned with deterministic yaw, and bounded inside old
legacy height and both horizontal half-extents (including 1mm collision
margin). This removes the square wall silhouette rather than adding a
larger obstacle. Original material is retained, no tint or palette guess.

Use the actual triangle-area centroid of the uniform shell as COM:
(0.000933, 0.469515, -0.000002)m in source space, actual area 2.552890m².
Visual and collision share this local center; body's custom COM is exactly
zero. Real empty-drum distribution is unmeasured, so this is a thin-shell
centroid estimate. Original game mass unchanged; Jolt auto-inertia is
still its convex solid approximation, not a full shell tensor or soft body.

Swiss height samples are current physical terrain query, piecewise
triangular on aligned 10m and active2m grids. Their common 2m subdivision
is exact. Clip each downward convex face to each overlapping terrain
triangle with Godot Geometry2D.intersect_polygons; maximize affine
terrain/hull plane difference at all clipped polygon vertices. This finds
support between mesh vertices and avoids floating on extrapolated slopes.
Verify computed support against exact current height, then seat with 4mm
clearance (numeric tolerance1mm). Invalid assets/sites or unsuitable
normals fall back to original target. No terrain edits, no gravity changes.
Collider has explicit `geographic_contact_material=metal` for the
separate geographic cue review; metadata alone does not change legacy audio.

Established references: [SciPy ConvexHull](https://docs.scipy.org/doc/scipy/reference/generated/scipy.spatial.ConvexHull.html),
[Godot ConvexPolygonShape3D](https://docs.godotengine.org/en/stable/classes/class_convexpolygonshape3d.html),
[Geometry2D polygon intersection](https://docs.godotengine.org/en/stable/classes/class_geometry2d.html),
[RigidBody3D](https://docs.godotengine.org/en/stable/classes/class_rigidbody3d.html).

## Actual headless source/resource proof (no gameplay/render)
```sh
godot --headless --path . --script res://tests/swiss_authentic_barrel_qa.gd -- --swiss-authentic-barrel-review
godot --headless --path . --script res://tests/swiss_authentic_barrel_qa.gd -- --swiss-authentic-barrel-review --no-swiss-authentic-barrel-review
godot --headless --path . --script res://tests/swiss_authentic_barrel_qa.gd
```
Active 89/89, explicit negative and unflagged 49/49 each, all clean.
Actual DEM-only production registration: 8976 entries, 2263 legacy
barrel-category sites in this fixture, all arms exact canonical SHA256
`8ff8bb8248c07775fc4715d1d234cb557cccef7aa1c75105d6f56b399abc74e8`.
Full streamed reference count 8977 is a distinct fixture.

Twenty actual registered barrel sites spanning original radius distribution:
all20 source conversions active, zero fallback; off/negative all20 exact
legacy box transforms/resources; their identical placement SHA256
`cd769bc2682838206c568ac5e52768f6ebf4afec1ed4f99867905bcf921b230f`.
Active matching source mesh/hull, metal role, COM, margin, exact ID and
original mass/score verified. Max legacy world extent ratio 1.00000025
(float precision), minimum measured source and hull sample clearance
3.922mm, maximum nearest visual sample clearance6.050mm. The largest
actual interior support contribution is2.016mm beyond vertex-only
support. Non-barrel crate path unchanged; invalid/outside specs reject.
Actual source2m archived micro (26,34), SWISS-TARGET-4075: DEM changes
-0.26063m relative base; physical height query and source plan support
clearance4.004mm, exact source body instantiated only on active arm.

No full terrain mesh, actual tire collision, simulation of unparked barrel
stability, dynamic dent, audio audition, native/Web render, or performance
test was run. Those remain required, especially because now-authentic
geographic barrels are still rigid and the separate compact-career plastic
shell flag does not currently apply to Swiss. Full-map matching visual and
physical stability should be verified before default activation.
