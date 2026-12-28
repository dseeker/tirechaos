# Local plastic steel-drum contact review (opt-in, unreleased)

Base: released `6ec0c924`. This independent source experiment adds
`--career-plastic-barrel-review` (default OFF) and
`--no-career-plastic-barrel-review` (explicit conflict wins). The ordinary
`--career-moving-props` option remains unchanged: without the new option,
its crates and drums use their previous solver and visual-only dent paths.
With the new option *alone*, only ordinary non-catalog supply drums in the
next-generation descent/Free Exploration instantiate the finite 19 kg body;
existing wooden crates, catalog equipment, wildlife, light cartons, and
Avalanche's intentional burst-barrel game mechanic are not changed. The new
option is not yet a player settings control or verified Web export feature.

## Why this approach

The existing [movable-prop work](MOVABLE-PROPS-QA.md) already used real Jolt
contact, a persistent dented mesh, and conserved crate panel inheritance.
Its drum collider deliberately stayed an undamaged cylinder. The default
legacy static proxy can still shatter into debris, so a separate barrel-only
route is useful without silently enabling other experimental physics.

Reviewed existing Godot 4.8 [PhysicsDirectBodyState3D](https://docs.godotengine.org/en/4.8/classes/class_physicsdirectbodystate3d.html),
[ConvexPolygonShape3D](https://docs.godotengine.org/en/4.8/classes/class_convexpolygonshape3d.html),
[SoftBody3D](https://docs.godotengine.org/en/4.8/classes/class_softbody3d.html),
[Destronoi](https://github.com/seadaemon/Destronoi) procedural fragmentation,
and [Jummit's destruction plugin](https://github.com/Jummit/godot-destruction-plugin)
(presegmented Blender/rigid-body fracture). Jolt's elastic soft-body solver
is valuable for flexible objects but is not a calibrated permanent steel
plasticity simulation. The two fracture workflows create separate pieces,
which does not suit a ductile, intact drum. No external plugin, demonstration
asset, or dependency was imported. Reuse the game's existing licensed metal
material and persistent generated mesh.

## Runtime contract

- Exact original radius .42 m, 1.0 m height, mass 19 kg, explicit inertia, and
  low restitution before first contact. The initial cylinder is unchanged.
- In `_integrate_forces`, project actual measured manifold impulse onto the
  outward radial side direction at the actual body-local contact point
  (Godot reports the contact point in world coordinates). Gate locally on
  inward relative closing speed from the existing sampled translational
  witness, not on all tangential speed. The reduced-mass projected energy is
  an **estimate of available closing energy**, bounded by existing relative
  translational energy, not measured plastic work or a steel stress curve.
  Protected cap and separating contacts cannot supply a new side dent.
- The existing dent depth/width law is bounded. Review retains up to eight
  local patches, merges only genuinely nearby impacts, and never rewrites
  unrelated old damage if the budget is spent. The visual shell remains
  intact; no barrel fragments are created.
- Outside the actual solver callback, the existing deferred delivery installs
  at most eight axial height bands once any physical inward clip exceeds
  4 mm. Unaffected bands use exact-radius cylinders, affected bands use a
  bounded 64-point circular cross-section clipped against local inward
  support planes, then extruded as convex collision hulls. The 75% depth
  multiplier, conservative minimum vertical influence, 85 mm clip cap and
  protected rim make this intentionally coarser than the rendered shell.
  Adjacent bands overlap 8 mm internally to remove the coplanar ray/contact
  crack; all vertices remain inside the original .42 m radius / ±.5 m height.
- Fixed original local mass center/inertia are retained, not a simulation
  of redistribution of steel mass. No velocity, transform or artificial
  impulse writes occur during proxy replacement. The first solver impact
  precedes any shape update; later contacts can see a physical inward change.
  Existing unique score ledger and first-hit displaced classification remain
  intact. Trace adds review fields only when the opt-in actually runs.
- This is a conservative **local rigid plastic-shell approximation**, not a
  full soft-body/FEM steel simulation or a geometrically exact concave shell.
  Existing replay retains body transform but does not rewind dent history;
  broader chain, streamed reactivation and replay history remain to verify.

## Reproduction and actual local evidence

Godot 4.8 stable (`6b1d9928d`), actual Jolt at 120 Hz, headless. No renderer
comparison or GPU frame performance claim. Run from `godot/` after import:

```sh
godot --headless --path . --script tests/career_plastic_barrel_qa.gd -- --career-plastic-barrel-review
godot --headless --path . --script tests/career_plastic_barrel_qa.gd --
godot --headless --path . --script tests/career_plastic_barrel_qa.gd -- --career-moving-props
godot --headless --path . --script tests/career_plastic_barrel_qa.gd -- --career-plastic-barrel-review --no-career-plastic-barrel-review
godot --headless --path . --script tests/career_plastic_barrel_qa.gd -- --career-moving-props --career-plastic-barrel-review
godot --headless --path . --script tests/career_plastic_barrel_qa.gd -- --career-moving-props --career-plastic-barrel-review --no-career-plastic-barrel-review
godot --headless --path . --script tests/career_movable_prop_qa.gd -- --career-plastic-barrel-review
godot --headless --path . --script tests/career_moving_crate_studs_qa.gd -- --career-plastic-barrel-review
```

Controlled genuine solver contacts: a 0.36 kg bicycle tire at 13 m/s
strikes the 19 kg drum. The first impact witness (impulse, relative energy,
coordinates, post-contact linear/angular motion, pose) is byte-identical
across the six flag arms. Actual 5.059624 Ns total, 4.829671 Ns radial,
29.705337 J estimated radial closing energy. Visual depth .05484795 m; actual
Jolt ray hits inward support radius .38740623 m instead of .42 m, opposite
and protected rim approximately .42 m. The existing cylinder remains .42 m
at the same point when disabled. Then a second heavy-truck tire strikes the
**same already moving** drum from the opposite side. Actual 164.1263 Ns,
second rendered depth .1176 m, actual new contact radius .34287220 m and
first physical radius still .38740617 m. One unique ledger target, no shatter,
no replacement body, original mass/inertia, immediate pose/linear and angular
velocity preserved; no manually injected contact or score. 

The first axial-band design was rejected locally for one exact seam miss in
84 actual Jolt ray tests. The 8 mm internal overlap corrected that result:
all 84 rays hit bounded support. Actual gravity-on flat floor test after both
impacts: 625/720 ticks contacting the ground, minimum center clearance
.42000020 m, initial and peak energy 1035.08635 J equal, final linear/angular
speed zero. This demonstrates one actual rolling/support scenario, not general
proof over every terrain/impact combination.

Existing movable prop test 9/9 and the existing stud/material crate test
15/15 passed in default and active arms. The crate actual solver result rows
matched exactly with/without the new barrel-only option. The new review is
not a new wood fracture feature.

Production entry point (use an isolated user data directory):

```sh
godot --headless --path . --script tests/career_plastic_barrel_live_qa.gd -- --career-plastic-barrel-review --v04-world-preview --plastic-live-stage=1
godot --headless --path . --script tests/career_plastic_barrel_live_qa.gd -- --career-plastic-barrel-review --no-career-plastic-barrel-review --v04-world-preview --plastic-live-stage=1
```

The test uses the real universal Free Exploration card, actual Highland
stage chooser, actual Atlas tire/ground confirmation and real launch button,
aiming at a pre-existing authored ordinary drum on a physically clear route.
No target relocation, injected tire motion, fake contact, score or career
unlock. This authored Highland stage has seven ordinary supply drums and
zero other moving props under the barrel-only opt-in. The stage 0 Irish
preview currently has no ordinary supply drums after existing catalog and
starter carton conversion; do not imply this coverage on every mountain.
Catalog and geographic stage expansion requires separate per-object physical
mass/hull/target audit. Final exact positive local production entry test 12/12: Highland B1-SITE-115,
actual launch point (1116.661, 193.4951, 444.757) with 10 m/s launch,
real solver total 208.129700 Ns and radial 191.827484 Ns, 746.092495 J
estimated closing energy, .1176 m visual dent and five clipped bands. The
actual body moves from (1119.061, 192.6246, 444.757) to (1119.19, 192.5796,
444.7534), actual velocity (7.625808, -2.234645, -.019698) m/s, one unique
hit and 125 gameplay points, no retirement or target shatter, ordinary
career save bytes unchanged. The actual adjusted shape revision has no
velocity/mass/inertia writes. Player score here is read-only exploration
score, not earned career progression. Native/Web frame and broader gameplay
checks remain separate from this source-only gate; do not ship by default.

Final six-arm exact controlled matrix: 15/15 each positive and combined
moving-props/positive; 11/11 for off, old-only, conflicting-negative, and
combined old/conflicting-negative. First physical witness byte-identical
in all six. Exact public Highland conflicting-negative 6/6: same seven
ordinary target identities remain on their legacy static path, no other
moving props and unchanged ordinary career save. No script/runtime errors
in these final headless runs. Actual log SHA-256s: positive controlled
`836778c6046ea65f27d0e147a762b2a40902a2b1105df6f3670704757931e8c6`;
active public Highland `c594a23f3f9ab6834f3a4da57561aa10244a00befb0f7b586a4ebbe6f390792c`;
conflicting-negative public Highland `20aed364b448f14fc24c2faacc096a4d227303321b6a416265f0edaaa798c14b`.
