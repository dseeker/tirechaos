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

The height-cache-only checkpoint established exact pure query parity;
subsequent real workloads below measure actual settlement and headless
timing. Native rendered FPS remains unmeasured.

## Supported-body settle rule (Dec 26)

The previous real Factory 300/500 benchmark hit its 180s fixture horizon;
one body was not truly rolling but intermittently exceeded the old 1 rad/s
angular threshold (observed ~.016–.021m centre drift over 5s, max .129m/s,
angular max 1.37rad/s and orientation excursion .16–.21rad on real support).
Other bodies still travelling 9–18m per 5s were genuinely rolling.

The supported rest rule is now the normal default, using a complete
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
The earlier explicit `--storm-supported-rest` command-line flag remains
compatible; use `--storm-legacy-rest` for the previous threshold-only rule
when diagnosing or running matched comparisons (legacy wins if both are
passed). The benchmark runner likewise supports `--supported-rest` or
`--legacy-rest`; omitted flags now choose normal supported rest. The
actual configuration is recorded on each plan confirmation and native
rest evidence is required by CI for default preview and scored releases.
The previous fallback remains separately gated by an actual 100-tire run.
Four additional resolver assertions cover default, old explicit supported,
explicit legacy, and both flags.

### Nine real regional/class runs prior to default activation

All runs used actual normal game scene entry, fixed-step 120Hz headless,
ordinary real launches, actual Jolt collisions, trace validation and
isolated player data. These are representative combinations, not a full
map × count × tire class × release pattern matrix. The source change that
selects the proven rule by default does not change witness thresholds,
launch, physics, collision geometry or score logic.

| Region / real tire | Count | Pattern | Natural settle s | Hits / base / final | Record |
|---|---:|---|---:|---|---|
| Factory / mixed stock | 100 | Dump | 74.833 | 26 / 920 / 1394 | Saved |
| Factory / mixed stock | 300 | Dump | 108.900 | 30 / 1060 / 3212 | Saved |
| Factory / mixed stock | 500 | Dump | 177.392 | 28 / 1020 / 3091 | Saved |
| Urban / mixed stock | 300 | Dump | 126.725 | 22 / 1000 / 1530 | Saved |
| Summit / earned child bike | 100 | Dump | 191.600 | 25 / 1020 / 1520 | Class-specific saved |
| Summit / ultra mining truck | 100 | Dump | 104.008 | 49 / 2080 / 2580 | DEV recordless |
| Beach / mixed stock | 300 | Wave | 375.900 | 22 / 1140 / 1796 | Saved |
| Cosmic / mixed stock | 300 | V-formation | 114.692 | 28 / 1060 / 3244 | Saved |
| Legacy Mountain / mixed stock | 300 | Spiral | 327.700 | 23 / 1380 / 2111 | Saved |

Factory runs exact source c1ed626c1ed2bdc8f83588c982980a442a5747a6.
Other six exact source 366bdcf5d1126bbfc511f8676251deff68791311.
Factory prior threshold-only 100 natural67.983s, 300/500 incomplete
at 180s benchmark observation horizon. All three candidate Factory
runs preserved identical per-target source, chain depth and points;
some concurrent hit ordering rows changed at 300/500 only. Exact isolated
record files and full causal trace validators passed. Terminal supported
awake bodies 2/5/7 respectively, global quiet5s. Observed old→candidate
script p95 µs424→572/952→1317/1501→2008; wall-step p95
1546→1685/2382→2737/3053→3786. These are live observations under
different machine load, not controlled render FPS or a claim of increased
game throughput.

At 70s in the Factory300 actual run, body285 was supported with measured
.12585m/s linear and 1.30865rad/s angular, .02002m max drift and .19043rad
orientation excursion across a 24.38s witness; genuinely rolling body114
still travelled at 3.57m/s and 11.16rad/s and postponed terminal.
Beach remained in legitimate motion over six minutes: actual 99 shoreline
drag contacts; Cosmic used physical gravity .34; legacy Mountain
reached all sections and 36 physical hazards. Actual Summit light and
ultra tire classes had Jolt solver mass and shape readback; both reached
all sections, ultra speed peak58.10m/s, and ultra DEV run saved no result
file. This is not a general duration bound or proof for every permutation.
There is never an elapsed-time game cutoff or early deactivation.

Evidence archive SHA256:
- Factory matched baseline: 80d5fda4920d5fdfa52f84ceb6bd74b48857337343ba7c3e498e4a4f296e44b1
- Factory candidate: 85850c4e247512f6d6f18a91eb9935de8bedb257a4bd6cf2b3e2d6e87e325976
- Summit child100: d854753a01661e78fb19f004741a2cf8978ac147f4b231cb9a69417206034b74
- Summit ultra100: 5f9bdd1014ae8508c9ab3d3adfcb40bd54923da1102b0e441b6746ef563028f1
- Urban300: d984b33b52251080ee5543ca47b466e0c1ecea2078b7b79424071664df614c16
- Beach300 wave: beb2d99b07b95213cc26e8fce6c668289c0144854a2befd114681a965b40b913
- Cosmic300 V: ebd30036376ec1df62ccdd72edc90512e92a27f6d93ccb1d8b5ce61d343dc153
- Mountain300 spiral: 0f507e9a94688c8e72347220cc6813ddb2becb83e6eb66624f4d17cde4b1917f

Full release gate still required on the exact combined source, including
actual browser performance/controls and desktop packaging. No software
headless measurement establishes rendered GPU FPS.

### Prior isolated default activation verification

Exact prior source 7c6513a2645aa4a60619f3323d343dd96b1f30d6 passed a fresh
editor import and actual campaign runner focused selection:
storm_supported_rest, storm100, storm_legacy100, storm_records and
avalanche_tire_selector. Five suites, 113 assertions, four strict causal
trace validations; not the entire native/browser release gate.

Both scored Factory100 CI fixtures and their actual five-tire previews
had exactly the same ordered target/source/depth/points/subtotal ledger.
The normal default selected the supported physical witness without any
CLI flag; the explicit legacy fallback selected the original
threshold-only behavior and had no supported witness.

| CI fixture | Natural settle s | Hits / base / final | Ordinary record |
|---|---:|---|---|
| Supported default | 74.833 | 27 / 1000 / 1515 | runs=1, best=1515 |
| Explicit legacy fallback | 67.983 | 27 / 1000 / 1515 | runs=1, best=1515 |

These figures differ from the earlier benchmark layout because the
campaign QA deliberately removes and reinserts a prop prior to its
normal release. Actual supported preview and scored result witnessed
global quiet5s, scored run with two supported awake witnesses. Actual
two-run Urban persistence across scene recreation passed, no unplayed
Beach score was created, and developer giant selection/canonical
4700kg body readback passed without a written score record. The
ordinary fresh profile still locked the giant and allowed the earned
child-bike class under a distinct filename. Evidence archive SHA256
7f0c5ff1336d900e3e3223e3879a5a62f90f6d9de8d6481a9dc5c6fbc26c63c1.

Rebased onto the independently repaired v0.4 core fe03ac99437d3e0a0bebb65716b7901d42f9e8bf.
The exact rebased source must pass its hosted focused regression and a
subsequent full release gate before promotion; the prior evidence alone
does not prove an untested combined commit.
