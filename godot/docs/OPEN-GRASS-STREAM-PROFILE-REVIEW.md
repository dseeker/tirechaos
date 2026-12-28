# OpenGrass stable stream timing and packed buffer experiment (held/rejected)

Isolated exact source `ea2083a90e21b526b355bc3cece55d8fbfeb6f56` clock fix.
No mapped population/natural/survey source mix, no physics/score/pressure,
mesh/shape, source root, shader, registry/default or cap changes.
Independent `--open-grass-stream-profile` (negative
`--no-open-grass-stream-profile`) records actual source record generation,
plan grouping, per-instance upload/AABB, and stable sync prime/incremental
timing separately. `--open-grass-packed-buffer` (explicit negative wins)
is a held native-only experiment for actual independent blade roles, not
legacy botanical meshes. Older authored parent negative handling is separate;
new option respects explicit parent negative. Default paths unchanged.

Official Godot 4.8 [MultiMesh performance guide](https://docs.godotengine.org/en/4.8/tutorials/performance/using_multimesh.html)
and [RenderingServer buffer layout](https://docs.godotengine.org/en/4.8/classes/class_renderingserver.html#class-renderingserver-method-multimesh-set-buffer):
3D transform with custom data uses 16 floats per instance, row-major
12 transform floats followed by four custom data channels. Candidate builds
this exact CPU packet once, caches constant mesh bounds per actual group,
uses identical transformed AABB and .5m conservative grow, and assigns the
actual MultiMesh buffer in one call. Same root/world seats, custom data,
mesh, shading, cull bounds, role identity, draw count and caps by source
construction. Headless dummy renderer **does not prove native/Web actual
renderer buffer readback or rendered visual equality.**

## Actual local source results

Actual authored Highland ordinary legal Free Explore 4700kg mining tire,
same route and actual active solver ticks. Run
`godot --headless --path godot --script res://tests/open_grass_stream_profile_qa.gd -- --v04-world-preview --stable-regional-ground-stream --open-grass-tread --open-grass-ground-contact --open-grass-stream-profile --open-grass-packed-buffer --trailer-fixed-clock --grass-stage=1 --grass-profile-short-local`
with independent local data directories, baseline adds
`--no-open-grass-packed-buffer`. Actual READY snapshot before release,
then reset instrumentation and measure actual moving window separately.
Both 29/29 scoped local checks, all36 physical sample rows, four CPU root
cohorts and full live 3-second contact atlas/index exact equal. Actual
committed source cell [410,-133] has 1,969 source records. CPU packet
SHA `4192fa0f9be846ac1a677952b890f6be4801254f8e730ef5e256bf41ee58d9d1`
identical; every row-major decoded transform/custom data equals original
actual committed CPU source record, conservative AABB exact by construction.
No actual new native renderer readback/framebuffer accepted.

| Actual local CPU timing | Existing setters | Packed experiment |
|---|---:|---:|
| READY total prime sync | 8,026.77ms | 8,779.96ms |
| READY source record generation | 7,155.44ms | 7,694.58ms |
| READY plan grouping | 354.35ms | 387.31ms |
| READY per-instance upload/AABB or packed prepare+submit | 113.29ms | 307.93ms |
| Moving cumulative incremental sync | 2,385.77ms | 2,054.22ms |
| Moving source record generation | 2,151.67ms | 1,800.38ms |
| Moving plan grouping | 116.99ms | 107.70ms |
| Moving per-instance upload/AABB or packed prepare+submit | 35.20ms | 72.76ms |

The experiment increases the measured upload-related CPU cost ~2–2.7×,
even though shared-host timing variance elsewhere changes total moving
duration. Baseline upload/AABB is only ~1.5% of moving sync; exact source
records account for ~90%. **Do not recommend integrating/enabling packed
GDScript upload.** Keep as rejected source-only experiment, not evidence that
native renderer shape is proven or that software-GPU game performance is
qualified. Real next bottleneck: repeated exact height corner generation
for dense visual source blades; investigate immutable per-cell exact corner
cache independently (no approximation or change to authoritative mesh).
No hosted job added.
