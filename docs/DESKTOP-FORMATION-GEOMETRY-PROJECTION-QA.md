# Giant Formation oriented source geometry diagnostic (held)

Direct f16356a53a1edfc7133493b0311efed28d21ebff. Three QA/docs paths only.
No game runtime/optics change. Keep original giant invalid-corner observations,
old source RED, and all existing READY and moving gates unchanged.

The actual giant source conservative camera-aligned cube is inflated by a
sphere built from the authored per-mesh AABB and .4 radius extra cull margin.
Sealed actual 365c positive invalid poses showed 318/429 cube-corner misses,
but this is not the actual tire silhouette. Need actual source geometry first.

New actual native headless extraction uses exactly the previous legal frozen
READY source UI preparation and tire selection (not a moving input QA). It
never updates or sets the camera. Reads actual visible MeshInstance3D
global transforms, Mesh and node AABB equality, actual authored extra cull
margin, every source surface and all actual unique local vertex positions.
The actual active material must be the exact source
career_tire_preview.gdshader SHA256
bf5b11240ac2fc91132b191ac5ab6b4d5c7f1ad5c570bf5d23967900c2cf0fb4
(Git8367d39265ebfe197efa6695cd0d6ea1226eea31).
Its actual vertex branch can move vertices only for nonzero contact strain
or thermal_char>.62. Require actual material or actual RenderingServer
default readbacks verifying both strain zero and thermal sag inactive;
unknown stays RED. The actual rest vertex displacement bound is then zero
for this frozen source only. The authored cull-margin AABB is a separately
projected conservative bound, not a proof of maximum dynamic deformation.

Independent NumPy projection uses each of the 2400 sealed actual camera
poses and actual projection matrices, not synthetic positions or a new
camera. Exact source tire position/body/velocity/state/tick/ledger,
source radius/envelope and settings must match. First reproduce every
original actual engine camera-aligned cube frustum count; a mismatch is RED.
Then project every rest vertex, every oriented per-mesh AABB corner and
every oriented authored-margin expanded corner, recording outside counts,
minimum depth and analytical full-fit focal at the same camera pose.
Also report .82 margin caps and potential 18mm coverage. These are geometry
predictions, not actual alternate optical camera or raster evidence.
No forced camera pose or source geometry. A possible future 18–24mm path
requires a separate actual native optical fixture with independent genuine
rendered frames, no known near-plane conflict and saved OFF/negative parity.
No extreme ~7mm lens based solely on inflated cube or claim of current full
giant framing.

Official API reference:
https://docs.godotengine.org/en/4.8/classes/class_cameraattributesphysical.html
https://docs.godotengine.org/en/4.8/classes/class_shadermaterial.html

Actual commands (one fresh disposable XDG path containing formation-geometry-qa):

```bash
godot --headless --path godot --editor --import --quit
godot --headless --path godot --script res://tests/formation_geometry_projection_qa.gd --check-only
FORMATION_GEOMETRY_QA_ISOLATED=1 FORMATION_GEOMETRY_QA_PROFILE=positive \
FORMATION_GEOMETRY_QA_TIRE=ultra_mining_truck \
XDG_DATA_HOME="$ARM/data" XDG_CONFIG_HOME="$ARM/config" XDG_CACHE_HOME="$ARM/cache" \
godot --headless --path godot --script res://tests/formation_geometry_projection_qa.gd -- \
--v04-world-preview --capture-mode --capture-stage=0 --formation-lens-review
OPENBLAS_NUM_THREADS=1 python tools/formation_geometry_projection_qa.py \
--mesh "$ARM/data/godot/app_userdata/Tire Chaos- Reforged/formation-geometry-witness.json" \
--camera <exact-f163-positive-giant-actual-witness.json> --out <new-report.json>
```
