# Authentic Swiss barrel visual dent review (default off)

Stacked only on the independent authentic Swiss barrel source candidate
`fabaa59fbfc6e9b1e5920638cd070591d64a7b5e`, not on material cue or compact
plastic shell candidates. Both `--swiss-authentic-barrel-review` and
`--swiss-authentic-barrel-dents-review` required. Either explicit negative
disables its respective feature; `--no-swiss-authentic-barrel-dents-review`
returns exact source barrel physics/visual behavior. No public defaults.

## Actual gap and design
Released compact career optional CareerMovableProp generates a plastic
visual shell but retains a rigid cylinder collider. The separate compact
physical-shell review does not cover geographic Swiss. The authentic Swiss
source mesh/hull candidate is a plain finite rigid body with no dents.
Its one-time scoring event skips already-scored source IDs, so attaching
damage to ledger events incorrectly misses repeated physical contacts.

Here only actual tire Jolt normal impulse/point triggers a bounded, local
visual indentation on the authentic CC0 Poly Haven source mesh. Read the
previous exact solver frame tire and finite barrel translational/angular
velocities at their contact points. The barrel records its own read-only
frame-stamped state; actually sleeping zero-motion snapshots allowed,
stale moving state and frozen bodies rejected. Use positive closing normal
speed and actual impulse; cap the visual severity proxy by
min(0.5 * normal impulse * closing speed, 0.5 * reduced translational mass *
closing speed²). This is a conservative available-work proxy, not measured
plastic dissipation, true rotational effective mass, or FEM. No force,
impulse, pose, velocity, mass, inertia or collision-shape writes are made by
the dent observer. No additional score, foley or collision ledger logic.

Keep strongest qualifying contact per actor/frame, 12-tick cooldown,
at most five persistent side patches; reject tiny/non-closing hits, rim/axis
contacts. Source-local radial inset only, capped at45mm and14% local radius.
Source end rims protected; compact footprint has exact zero outside.
Defer mesh update outside physics callback. Preserve original UV, triangle
indices and existing PBR material; transform original authored normals and
tangents by deformation Jacobian, keep handedness. Shared source mesh
never mutated. Field stores only actual changed patches keyed by original
source ID, so a later valid constructor restores unscored source damage;
normal scored-target retirement, residency and no-respawn rules unchanged.

Official Godot references:
[PhysicsDirectBodyState3D](https://docs.godotengine.org/en/4.8/classes/class_physicsdirectbodystate3d.html),
[ArrayMesh](https://docs.godotengine.org/en/stable/classes/class_arraymesh.html),
[MeshDataTool](https://docs.godotengine.org/en/stable/tutorials/3d/procedural_geometry/meshdatatool.html).
This uses actual existing imported mesh attributes instead of replacing its
authentic PBR with a procedural cylinder.

## Actual compact Jolt proof
```sh
godot --headless --path . --script res://tests/swiss_barrel_dent_qa.gd -- --swiss-authentic-barrel-review --swiss-authentic-barrel-dents-review
godot --headless --path . --script res://tests/swiss_barrel_dent_qa.gd -- --swiss-authentic-barrel-review --swiss-authentic-barrel-dents-review --no-swiss-authentic-barrel-dents-review
godot --headless --path . --script res://tests/swiss_barrel_dent_qa.gd -- --swiss-authentic-barrel-review
```
Active21/21, negative/default13/13 each, all clean. Fixture creates actual
production Swiss authentic finite body/mesh/hull and real Swiss stage
acceptance/ledger, moves initial body to isolated gravity-free Jolt space.
Two real mini-car launches at initial10m/s relative to current body from
distinct sides; no post-contact position or velocity edits. A separate
actual4m/s weaker contact has identical source constructor and body
creation/retirement sequence in all arms. Not a full-map public run.

| Real contact | normal impulse Ns | previous normal closing m/s | estimated bounded work J | moved source vertices | max visual indent physical mm |
|---|---:|---:|---:|---:|---:|
| First | 45.793533 | 9.785577 | 224.058069 | 160/1126 | 23.354544 |
| Second same live body | 49.845715 | 9.799695 | 238.755857 | 306/1126 total | 23.606845 |
| Independent weaker | 17.623533 | 3.782700 | 33.332266 | 98/1126 | 9.070387 |

Both strong dent patches at distinct actual source angles 3.0211 and
-1.0900 radians. Second contact previous target linear velocity
(-2.741693,1.983981,0.977252)m/s and angular
(0.726291,1.433631,-0.875453)rad/s; real finite target peak speeds
3.721761 and 6.531080m/s. Same exact source ID still scored only once,
440 points. Actual physical hull resource identity, 156 points, original
14kg fixture mass and custom COM unchanged after both actual solved hits.
All 623 protected rim vertices unchanged exactly; indexed topology,
UV/material unchanged, finite tangent basis/normal and no expanded radial
geometry. Actual source constructor restores persistent records; scored
source guard remains unchanged (fixture constructor check is not a scored
respawn through normal streaming).

Across all three arms the full JSON physics records for both strong hits
and weak hit match exactly; use json.dumps(sort_keys=True) on the two
logged physics records: SHA256
`1ab6c81745120f08b8bb58c1e9c0782f0ed77a8ab293a34977ec90b798a5bde1`.
Includes both target/tire positions/velocities, normal impulses, target
spin/orientation, base score and hit count. Authentic source resource
regression with dent explicit negative also passed89/89 with identical
previous registry/placement hashes `8ff8…74e8`/`044a…1ec9`.

## Limitations
This is deliberately visual-only local plastic deformation of the actual
source shell; the original conservative convex collider does **not** dent
or deform. It remains at the original envelope, so contact can occur a few
centimeters outside the displayed depression. No full softbody, FEM,
material yield calibration, or actual impact energy dissipation claim.
The next physical candidate needs bounded segmented source shell colliders
inside the original envelope, no support gaps, safe deferred replacement,
real repeated solver contact and momentum/rest stability proof. The
existing separately tested compact plastic proxy is a useful starting
pattern, not a geographic implementation. Native/Web actual rendered
closeups, full streamed gameplay, profiling and source material appearance
review remain pending; no render or hosted dispatch made here.
