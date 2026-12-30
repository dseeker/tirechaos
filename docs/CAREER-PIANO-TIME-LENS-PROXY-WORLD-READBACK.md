# Isolated proxy effective world readback correction

Exact prior b16e4c88f1bc918aa6b3922ffd4227271ae15808 actual
24/27 remains RED. All three groups had actual mesh identity true,
30 visuals, begin=true, finite_actual=true, actual 481 internal steps
and exact common camera/projection/optics/mesh rows; sole false
subpredicate separate_world. Both-framed when paired:112/112 at30,
224/224 at60,448/448 at120. Actual live gameplay source snapshots,
settings and progress unchanged. No rerun or broad qualification
from that evidence.

Official exact Godot 4.8 stable source (6b1d9928daae3867beddb1110a99468b4b09cf34):
[Viewport C++ source](https://github.com/godotengine/godot/blob/6b1d9928daae3867beddb1110a99468b4b09cf34/scene/main/viewport.cpp#L4531-L4546)
shows get_world_3d returns assigned world_3d, while find_world_3d resolves
own world first. The rendering viewport binds its scenario from
find_world_3d. [Node3D source](https://github.com/godotengine/godot/blob/6b1d9928daae3867beddb1110a99468b4b09cf34/scene/3d/node_3d.cpp#L989-L994)
also resolves via viewport.find_world_3d. The old QA compared
active node worlds to the assigned property rather than effective
own-world. This is a readback API error, not evidence that prior world
was definitely isolated: old witness lacks effective IDs.

Successor requires actual valid own-world resolution, exact active camera
and both mesh proxy nodes in that effective world, distinct valid
source and active object IDs, distinct physics spaces and distinct
rendering scenario RIDs; raw all IDs and old getter predicate
retained. Independent actual raw verifier adds the same strengthened
relational gates. No scene construction, lens, timing, samples,
source geometry, scores, acceptance tolerances or production behavior
changed. No full handoff/raster/live gameplay qualification even
if the actual effective world gate passes.
