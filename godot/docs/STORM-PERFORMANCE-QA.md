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

## Supported-body settle candidate (Dec 26)

The previous real Factory 300/500 benchmark hit its 180s fixture horizon;
one body was not truly rolling but intermittently exceeded the old 1 rad/s
angular threshold (observed ~.016–.021m centre drift over 5s, max .129m/s,
angular max 1.37rad/s and orientation excursion .16–.21rad on real support).
Other bodies still travelling 9–18m per 5s were genuinely rolling.

`--storm-supported-rest` is a candidate (not default yet), using a complete
five-second real supported pose witness on awake tires and visible props.
Jolt sleeping bodies remain naturally quiet. Require finite linear speed
<=.18m/s, angular <=1.5rad/s and actual shape rim speed <=.72m/s, a bounded
.04m spatial/.25rad orientation envelope, plus no coherent net translational
or rotational creep. The actual shape extent measured along the actual
collision ray normal must remain within 4cm of a supporting plane; query
20Hz only on low-speed awake bodies, with velocity/pose checks each tick.
The existing independent global 5-second quiet hold still applies. Any
body can wake/roll after it has a witness; it is never frozen/slept until
the existing whole-run final result. No score, hits, physics, launch,
cutoff or out-of-region changes.

Focused isolated exact Godot 4.8/Jolt witness QA: 11/11, including bounded
oscillation at measured amplitudes/speeds, rejected continuing rolls,
coherent creep/spin, unsupported/interrupted and giant rim motion, actual
sloped collider support vs elevated body, awake rigid-body physical
settlement without forced sleep and real impulse invalidating rest.
This focused fixture was followed by actual matched and selected-class/region runs. Add `--supported-rest` to the benchmark runner to enable the candidate and include terminal witness in raw JSONL.

| Actual scenario | Natural physical settlement | Unique hits | Result score |
|---|---:|---:|---:|
| Factory 100 stock | 74.833 s | 26 | 1,394 |
| Factory 300 stock | 108.900 s | 30 | 3,212 |
| Factory 500 stock | 177.392 s | 28 | 3,091 |
| Summit 100 earned child-bike | 191.600 s | 25 | 1,520 |
| Summit 100 developer ultra-mining | 104.008 s | 49 | 2,580 (recordless) |
| Urban 300 mixed stock | 126.725 s | 22 | 1,530 |

Actual Jolt causal traces passed; normal class-specific records saved, developer ultra recordless. No artificial stops or body deactivation. Factory compared source c1ed626; Summit/Urban exact 366bdcf. Remaining Beach/Cosmic/legacy Mountain and alternate release patterns are not yet validated. This candidate stays opt-in, not blanket default, until the broader mode gate passes. Headless measurements are not render FPS.
