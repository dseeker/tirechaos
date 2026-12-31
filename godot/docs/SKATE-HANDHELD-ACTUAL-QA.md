# Grounded Skate handheld review (held / opt-in)

User-facing goal: the default career Skate view should feel like a crouching camera operator following a real rolling tire, not a rigid camera mounted to it or a lens buried in the terrain. Preserve the actual tire scale, physics, launch controls, scores and camera-switching behaviour.

## Runtime scope

- Optional startup-latched `skate_handheld_review`, explicit `--skate-handheld-review` / `--no-skate-handheld-review`; default OFF; follows existing saved boolean semantics. No promotion or automatic preference migration.
- Same 18mm physical wide lens, fixed 0.68m crouched eye above actual terrain and fixed nominal 3.25m behind-three-quarter camera range for all real tire sizes. Independent damped heading, horizontal and vertical motion; bounded speed anticipation and small optional lateral/vertical drift. No tire spin / Y lock.
- Actual authored/collider terrain envelope includes the real 22cm camera sphere footprint and near plane, swept shape casts on motion, and bounded side steps around occlusion. Emergency repair only if the current eye itself became unsafe, measured and never silently presented as a routine cinematic cut.
- Look a little along the route, constrain pitch -27..+9 degrees for the child tire (+15 for radius >1m), damp yaw and roll; actual giant and high-airborne framing requires additional routes. The automatic director retains its existing impact and aerial camera decisions. Manual Skate may lose extreme airborne subjects rather than become a sky-only shot. The legacy direct re-aim after lens animation is bypassed only on the opt-in path.
- Reduced-motion disables decorative sway, bob and roll while preserving safety/visibility. Existing stock and explicit-negative camera paths are untouched. The shared rig also has standalone callers; this review only qualifies actual ordinary Irish career.

## Exact QA

Run the actual public scene `descent_next_gen.tscn`, clean fresh child tire, default 12m/s power, legitimate visible aim control and Space launch. No staged object/velocity/pose/tire/camera/score injection. All arms use the same held authored terrain and starter field. Independent actual stock/positive/explicit-negative at -25,0,+25; saved OFF and comfort persisted profiles at default aim; fresh isolated profiles. Compare actual sampled tire/velocity/score/ledger/state/save, stock versus negative and stored OFF camera parity. The positive camera must pass actual per-render-frame independent sphere/near-plane safety, stable eye, actual lower viewport static-ground rays, framing, projection scale, bounded steps/cuts and independent operator offset variation. Gate thresholds in the verifier are declared before any run; no post-hoc relaxation.

Separate actual native Forward+ software Vulkan/X11 runs for stock and positive retain real 1280×720 PNGs, actual camera and solver receipts, independent decoded PNG integrity/nonblank/unique check and actual lower ground-ray/near-plane/framing checks. Mandatory editorial review of actual pixels still separate. Software raster/headless are not physical user GPU or perf evidence; no quality/release claim until exact actual gates and editorial review pass. No main/production workflow activation.
