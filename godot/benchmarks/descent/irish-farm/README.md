# Irish farm structures and measured collapse

First-level prop art only. Ireland's existing three disconnected wall
sections keep their lateral gaps; no side-path boundary was added.
Highland and later stages retain their existing structures. Targets remain
51 sites and ordinary direct/chain scoring remains unchanged.

- Six authentic Poly Haven CC0 moss/weathered rock scans, 11,397 faces in
  the optimized shared source. 161 individually modeled base stones and
  69 loose capstones in 23 short wall sections. Individual convex hulls
  are derived from the actual scan, never a hidden continuous wall slab.
- Three open pitched corrugated-metal shelters with weathered PBR timber
  boards, chamfered grain-aligned geometry and matching structural
  colliders. Nine sparse fence spans, 18 separately modeled rails.
- 32 local breakable sections, not an enclosing fence. Actual contact
  releases only the local capstones or rail pair into massed Jolt bodies
  with collision shape matching visible geometry. The capstone momentum
  is concentrated toward the measured contact, with the supporting stack
  carrying the vertical reaction. The aggregate transfer is bounded by
  measured tire impulse and pre-contact tire kinetic energy. No artificial
  tire re-launch and no new score target. Existing debris-contact chain
  scoring can award real secondary target hits.
- Ireland crate shards now use chamfered textured boards, barrel shards
  reuse actual metal PBR maps, cairn fragments use the same scanned rocks.
  Mass is derived from modeled part dimensions for timber and stone.
- Existing slow motion, material Foley, dust, pause, debris replay and
  fixed-deflection telemetry are used. A tiny structural visibility
  snapshot also reconstructs intact versus released rails/capstones in
  replay, without resimulating old impacts.

## Physical verification

Staged local starts near the wall/fence are explicitly local probes, not
claims of natural summit trajectories. Actual Jolt contact triggers each
release; tests never call release functions or inject scores. **23 checks
passed** (real shape count, PBR maps, 51 ordinary targets, actual contact,
positive finite mass/momentum, observed motion, original collision
disabled, and pre/post structural replay visibility).

| Probe | Pieces | Total mass | Measured impulse | Initial aggregate momentum | Initial energy | Observed maximum movement |
|---|---:|---:|---:|---:|---:|---:|
| Dry stone | 3 | 227.74 kg | 265.16 N·s | 173.47 N·s | 74.44 J | 0.357 m |
| Timber rails | 2 | 22.60 kg | 298.13 N·s | 154.95 N·s | 531.25 J | 2.041 m |

Independent trace validator checks causal contact ID, one release/section,
finite actual piece mass/position/velocity, summed initial momentum and
energy, bounded transfer, and both material probes:

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --fixed-fps 120 --script tests/descent_farm_props.gd -- --capture-mode --low-quality --trace=/tmp/irish-farm.jsonl
python tests/validate_farm_trace.py /tmp/irish-farm.jsonl
```

This is localized breakable geometry with supported bases, not a fully
unconstrained stone masonry simulation. Heavy base walls and shelter
frames remain static physical hazards. Actual GPU performance, deeper
environment art and material acceptance remain real-hardware QA.

## Regression and rendering status

Nine actual headless suites passed **338 assertions**, zero failures:
campaign 62 (all six stages naturally cleared), ordinary playtest 78,
living world 29, carcass 58, controls 19, open world 16, campaign content
45, route sweep 8, focused farm 23. Separate route tests verified
divergent endpoints, actual travel beyond the old lateral limit, and
different naturally earned scores. Campaign content test specifically
verified an actual oblique wall deflection arming a ricochet and an
actual follow-up target collision awarding its chain bonus. Existing
ghost collision exception behavior passed. Standard trace validators
and two focused farm trace validations are stored alongside this note.
A concurrent route-sweep attempt was killed by memory pressure; the
same suite rerun sequentially passed. The pre-correction boulder-group
test had expected three boulders; farm structures now have a separate
collision group without changing the existing boulder count, and its
final rerun passed.

All new timber/stone texture maps use mipmaps; GL normal maps are
imported as normal data and the material uses mipmapped anisotropic
sampling. This is especially important for thin fence rails and small
lapping stone surfaces in a rolling camera.

An attempted native software Vulkan Forward+ detail run at 960×540 was
killed (exit 137) during shared parallel GPU/CPU memory contention before
a screenshot could be saved. No unrendered mockup is substituted.
`tests/descent_farm_views.gd` is the native entrypoint to reproduce
structure close-ups and staged actual wall/fence damage in the integrated
high-quality project. Real GPU frame-rate and visual acceptance remain
open; the focused and regression physics results are complete.
