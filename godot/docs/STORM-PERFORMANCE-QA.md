# Avalanche performance / actual selected-class benchmark (PERF-01 / Q05)

Exact baseline 570bf6c. Source scope: query performance and evidence
harness only. No reductions in requested tire count, collision masks,
solver contacts, tick frequency, world geometry, terrain, damping, launch,
scores, or terminal rules. Native rendered FPS and GPU performance are
not measured by these headless fixed-step tests.

## Hot-path finding and exact optimization

At each 120 Hz tick, the extent check queries every active tire and moving
target against the actual terrain. Summit height_for was recomputing
four analytic vertex heights, each with six Gaussian crests and six lip
terms, at every query despite already building the aligned physical mesh.
Retain the original analytic float64 vertex values in a bounded 521×121
array (504,328 bytes) and use the exact same triangle diagonal and
arithmetic. Each cached input is the original analytic result; visible/
Jolt mesh vertices still narrow once through Vector3, as before. Outside
or exactly at the final upper edge use original analytic extrapolation.
Store unchanged physical map bounds instead of recreating Rect2 per
active body. Cache immutable process CLI flags; compute summit-active
once per physics tick. The --storm-benchmark-legacy-height switch uses
legacy analytic game query for same-source matched A/B, not alternate terrain.

Actual Godot4.8 isolated cache QA: 20,005 varied queries incl exact grid/
edge/outside, **bit-identical** all source values, max error 0.0m.
Cache build 282.793ms, query legacy382.841ms vs cached23.876ms,
16.03x CPU query throughput measured on shared headless machine.
Not a 16x gameplay speedup. Pure test is registered in campaign runner.

Other observed limits: inactive pool bodies disabled/hidden; all active
tire-tire/target/world collisions retained, only first100 monitored/CCD
as existing contract; no blanket broadphase collision suppression.
Prior contact state scans active/targets/fragments while unburst
barrels remain (necessary prior velocity evidence for real contact
causality). Native-only replay snapshots and actual per-instance draws
are not in this headless measurement; profile these separately on GPU.

## Actual benchmark runner

From repository godot directory, with all source imports available:

    python tests/run_storm_benchmark.py --out /tmp/actual-storm-matrix --case factory100 factory300 factory500 summit_ultra100 summit_child100

Each case uses actual scenes/avalanche.tscn normal project entry, real
region selection and example plan, DUMP, real body pool, isolated save
directory, and actual JSONL trace. No injected motion, score or end.
Factories use calibrated mixed three-tire stock; giant selected Summit
uses explicit DEV recordless mode; normal earned starting child bike
selected Summit uses ordinary profile (not fabrication of career unlocks).
Optional summit_stock100, summit_stock100_legacy_height allow exact
source A/B, factory_ultra100 bounded alternate. Per-case wall timeout
360s. Compact game simulation horizon 180s, Summit 360s, only fixture
bounds: if exceeded, report incomplete not an artificial game result.
Completed selected earned run must write/read the class-specific record
and leave the legacy path untouched; DEV completed run must not write.

Report actual measured script tick p50/p95/p99/max (microseconds),
engine TIME_PHYSICS_PROCESS monitor (not solver-exclusive), observed
wall step intervals (includes harness/trace overhead), sampled collision
pairs/active bodies/islands/nodes/static engine memory (every 12 measured
ticks). Engine monitor may be delayed or update only periodically.
Record actual unique/direct/chain hit counts, target-hit speed
quantiles, barrel approach speeds, actual score/hits, physical terminal
and result. Trace unique IDs and base score must match actual terminal;
no invalid body events. A stock 500 geometry capacity is not proof of
real throughput. Never derive render FPS from fixed-fps headless.

Actual full workloads pending exclusive lane. Earliest source checkpoint
only proves pure height parity and query cost above, not actual in-game
speedup/settlement. Benchmark source parser and Python validation clean.
