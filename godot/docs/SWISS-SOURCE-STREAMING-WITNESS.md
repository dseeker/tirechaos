# Swiss native source streaming activation — actual detached Jolt witness

This is a reusable isolated terrain activation fixture building on the
verified three genuine Swiss source microtiles. **No production stage,
career, main, next-polish, renderer or Web changes.** It does not claim
hardware GPU performance, actual campaign gameplay or visual acceptance.

## Source and physics

* Actual official swissALTI3D 0.5 m source [55,38], [56,38], [57,38];
  the middle microtile spans the real E2784/2785 provider file boundary
  local x4040. Exact source acquisition and metadata are in the previous
  Swiss whole-map source catalog/review.
* Actual existing 10 m game resource raw-post SHA verified. Inactive
  microtiles use established exact 2 m national source chunk residuals:
  canonical archive SHA 0a1f98ebecd64607df762fb0d5e6d3ea6640f229a47f53ff86df13d4e33c702f;
  canonical full manifest SHA 2b6fef5f1e800f2f99a6f614b16b9b5abb383387e2cd3c74b930f82c965e36e3.
  Two packed fallback chunks [13,9] and [14,9] individually verified,
  decoded using established 8 m outer-edge weight against original base.
  Surrounding ring uses unchanged original 10 m base.
* Real 0.5 m neighboring source edges kept exact; outer edge feather to
  existing base, point query matches generated triangles. No invented
  terrain relief, path steering, collision shortcut or runtime download.
* Split each of three 160 m candidate microtiles into sixteen 40 m
  collision/render blocks. Existing supporting block ID is retained when
  a neighboring active source edge changes. Worker prepares source bytes,
  verification/grid and block descriptors off the main thread; main thread
  incrementally builds actual render mesh/Jolt shape and inserts it hidden
  and collision-disabled before commit. No scene operations on worker.
* Atomic handoff only if actual probe clearance to all changed blocks is
  >=18 m and no changed old collider is currently supporting probe.
  Disable old, enable new, update exact query in same transaction between
  physics ticks. Discarding an unsafe prewarm does not modify collision or
  source residency. Current fixture bounds source packs to two active
  .5 m microtiles, with actual 2 m or original 10 m fallback elsewhere.

## Actual result — Godot 4.8/Jolt, 120 Hz wall-clock paced

**17/17 actual checks passed.** A detached free rolling Jolt probe sphere,
not the campaign tire, received only initial explicit velocity (-55,0,8)
m/s. Initial actual pose was approximately [4275.21,711.41,928.58]; actual
path 385.319 m, 711 actual contact ticks, peak observed speed 51.016 m/s.
Actual crossing positions:

* x4160.0: z925.19, source [56,38]+[57,38] resident.
* x4040.0: z856.49, actual official source file boundary inside [56,38],
  source [55,38]+[56,38] resident.
* x4000.0: z819.83, second actual microtile boundary, same source pair.
* Probe naturally entered original 10 m outside z800; completed safe
  retirement while supported by unchanged original fallback, ended
  [3953.49,654.65,782.38]. No forced endpoint or motion after launch.

Four actual successful commitment transactions, including two grounded
handoffs retaining original supporting collider ids 38587598776 and
34493957920. Unsafe actual support replacement request rejected.
**Zero exact near-probe query height jump** in successful handoffs.
848 actual Jolt rays sampled source boundary, microtile boundaries, original
fallback and moving probe position, no misses, max height error
0.00014925 m. All 48 active strip blocks had an enabled real collider and
visible mesh, actual generated shape face count matched expected render mesh.
No below-terrain center or gross penetration of rolling probe.
These are real geometric/solver checks, not a GPU visual no-pop experiment.

## Measured bounded budget and remaining performance work

| Measurement | Actual observed |
|---|---:|
| Peak active native source microtiles | 2 |
| Peak live source triangles | 409,600 |
| Peak live strip source + 2 m fallback triangles | 422,400 |
| Peak prepared changed-strip triangles, disabled/hidden | 320,000 |
| Fixed surrounding original ten-metre mesh triangles (separate) | 6,144 |
| Peak Godot static CPU memory (includes loaded engine/resources) | 275,948,211 bytes |
| Initial static CPU memory before source fixture | 84,159,155 bytes |
| Max worker CPU-data prewarm | 262.015 ms |
| Max main mesh/shape stage slice while probe moving | 34.836 ms |
| Max initial two-block staging slice | 71.896 ms |
| Max elapsed preparation + clearance wait | 3,178.09 ms |
| Max atomic handoff after complete prewarm | **0.425 ms** |

Initial synchronous activation experiment had 155–234 ms commit stalls and
did not cross all seams; worker/hidden-block prewarm is a substantive
measured improvement. The next actual path crossed all boundaries but was
initially stopped at the source region edge before safe retirement; final
fixture allows natural path onto unchanged original fallback to complete
retirement. All earlier raw failure/partial logs preserved in evidence
archive; no concealed failed launch.

Even with fast commit, 20–35 ms one-block build slices in this CPU test
remain too expensive for an uninterrupted 60 fps target. Production
recommendation: smaller physical collision block build jobs or bounded
worker mesh-array generation plus per-frame time budgeting, visual
batching, render-side LOD transition, measured discrete/integrated GPU
playtests and multi-bearing real tire regression. No fixed 120/60 fps
claim. Source residency and geometry handoff now proven in this isolated
region; whole-map runtime still requires reviewed source packs and
production integration. Current fixture stages native **source terrain**
only; source-derived scenery/objects and texture residency require their
own native streaming budget.

## Reproduce

Use the prior whole-map canonical catalog plus bounded adjacent source
inputs, not full-resolution downloads of all 121 photo files.

    /usr/bin/python3 godot/tools/stage_swiss_neighborhood_fallback.py --archive /path/native-data.zip --out /tmp/swiss-source-neighborhood/fallback

    godot --headless --path godot --max-fps 120 --script tests/swiss_source_streaming_activation_qa.gd -- --source-neighborhood=/tmp/swiss-source-neighborhood

Run real wall-clock paced engine (no accelerated --fixed-fps simulation for
asynchronous deadline measurement). The verified run was a detached project
using only the game's exact existing Swiss DEM, SwissElevation script, new
source loader and runtime fixture, Jolt Physics and 120 Hz tick project
setting. Realistic future production streaming must keep exact source
identity and never swap beneath live tire support.
