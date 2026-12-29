# Held actual Web temporal replay QA draft
This private QA source is **not** a render candidate or an active workflow.
It does not include either a24cb835 or c02713cf; qualify each separately and
compose the QA observer only after source review. No browser launch has been
performed for this draft. Native headless settings parsing and synthetic
validator unit tests do not establish browser raster/timing or product quality.

Standard actual test_web.py checks a real 960×540 SwiftShader browser, actual
renderer and High .8, visible projected hero and capacity/query budgets,
READY/rolling/impact/supported terminal-or-off-map/countdown/automatic READY,
and isolated snapshots. Optional vegetation smoke at12/22/32m checks root caps.
Its ordinary read-only status samples every .25s, not an actual matching
render frame, and the snapshots measure neither shadow spin nor temporal alias.

New QA-only `?qa=1&temporal-review=images` connects the actual RenderingServer
frame_post_draw signal and stores at most 60 READY + 60 RUNNING (>=4m) rows.
There is no pause/synthetic motion/forced hit/score; the existing actual Space
route is used and the game continues to actual terminal plus retry. Observer
rows include actual process/physics IDs, camera/tire transforms, solver velocity,
actual projected slot/mesh bounds and real world/view-space vertices, real
score, distance, hit count and applicable regional ecology. PNG is obtained from
the same actual viewport post-draw with matching identities; inability to
read back actual Web image or consecutive IDs is intentionally failure, not a
fallback to unmatched browser screenshots. If the browser readback is
unsupported, later use an independently designed exact frame-coded screenshot
path; this draft does not claim that path exists.

Separate `temporal-review=timing` does no PNG or mesh array readback or ecology
snapshot. Actual frame intervals from monotonic post-draw time, median/p95/p99
and long frames >50ms are reported separately. Both observers have overhead
and image arm is expressly not valid for timing. No GPU timer query sample;
device extension availability is only a capability observation. Physical
device run must confirm actual renderer rather than a software fallback.
Use counterbalanced forward/reverse repetitions on the same browser,
driver, device and output; software-only results are correctness diagnostics.
Actual driver/version recording and dedicated GPU timing still require external
device instrumentation; no aggregate source result is called hardware proof.

Runner invocation after approved exact isolated composition/export and dependency
installation (Pillow + Playwright):
```
python tools/test_web_temporal_review.py --dist /actual/export --out /new/evidence \
  --pck-sha256 <actual-exact-sha> --experiment circle --mode images --device software
```
Sampling uses explicit URL option with stock/positive/positive+negative.
Circle stages exact same-PCK wrapper variants inserting only the two approved
constant launch flags in the existing explicit preview shell. Every PCK link is
rehash-verified. Actual renderer/device/output, errors and raw evidence retained.
Timing and hardware are separate runs, never inferred from images.

Validator rejects missing/unordered/duplicate frames, mismatched image IDs,
invalid/boolean/NaN values, actual pause, missing actual rolling progression,
wrong tier/backend/caps and decode/dimension failures. Image mode requires
real projected geometry for visible slots. Synthetic fixtures only test these
validators, not geometry/raster/physics. Exact cross-arm pairing includes full
actual poses, velocity, camera, tick, world, score, hit, size and time-scale; unmatched
rows are not compared. No automatic temporal or performance acceptance:
summary explicitly false pending analysis and independent paired device repeats.
World-aligned vegetation ROI and actual footprint centroid/radius/area metrics
still require the real raw frame series and analysis; no image score invented.

No changes to main, existing test_web, gameplay score or formal workflows.
