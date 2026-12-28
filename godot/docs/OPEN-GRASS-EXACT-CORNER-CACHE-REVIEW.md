# Optional exact source terrain corner cache — source review only

Independent source-only branch based on exact corrected clock source
`ea2083a90e21b526b355bc3cece55d8fbfeb6f56`. This is not the rejected packed
upload experiment, natural blade morphology, surveyed Highland adapter, or
mapped Irish population candidate. No workflow, registry/default, geometry
caps, source terrain/shader, or authoritative physics/score/pressure change.

The actual authored Highland CPU stream profile found ~90% of moving sync
time in source record generation, versus ~1.5% for individual upload/AABB.
Dense visual blade roots repeatedly queried the same expensive exact
fine-grid terrain corner elevations. [Godot MultiMesh performance](https://docs.godotengine.org/en/4.8/tutorials/performance/using_multimesh.html)
does not solve that source-query bottleneck.

## Optional exact algorithm

Use `--open-grass-tread --open-grass-exact-corner-cache`; explicit
`--no-open-grass-exact-corner-cache`, explicit parent
`--no-open-grass-tread` or legacy stream disables the new option. Current
older authored parent negative handling is separate. Only known immutable
authored Highland/Irish and named mapped Irish profiles inheriting the exact
integer fine-grid collision diagonal are eligible; unknown source owners
fail closed. Each visual-cell record generation owns a new bounded
dictionary of actual terrain-owner height values at integer grid-corner
coordinates. Use the same original double arithmetic, diagonal rule and
dynamic profile height function. Authoritative `collision_height`, all
actual collision/physics and ordinary surface queries are unchanged. No
approximate seat placement, root density/seed, stale cross-scene cache,
or GPU root relocation. Separate opt-in `--open-grass-stream-profile`
reports actual record/plan/upload and prime versus incremental CPU time;
instrumentation default off. No actual rendered acceptance.

## Verified exact source-query microbenchmark

Run `godot --headless --path godot --script res://tests/open_grass_corner_cache_microbench.gd`.
The actual profile code and actual previously observed source launch cells
are used; deterministic pre-acceptance candidate grid positions (39,204
per profile, three runs each). This is only an actual terrain-query/math
benchmark, not a loaded scene or full accepted-root gameplay gate.

- Authored Highland actual launch cell [410,-133] all39,204 double values
  and exact byte SHA
  `fdf7ad636b615587c16363c5fd473a1afcfc7c96f73367d8ea4e43187890638c`
  equal. Actual grid edge and both diagonal probes exact. Only83 unique
  immutable corner entries across nine cells. Direct times558.91/508.863/
  599.264ms vs cached42.606/51.26/89.362ms; median ~10.9× faster
  **source queries only**, shared local host.
- Actual loaded named Irish GLO30 DSM(30m)/2m mapped 2018 class, true
  prior default launch cell [-3,0], all39,204 query doubles and SHA
  `0af0a78df3cf8830e798773f1a7deca09f82ae442190cc654b7545a9e7cffd91`
  equal, actual boundaries/diagonals exact;81 unique corners. Direct
 162.891/136.801/124.403ms vs cached91.84/62.636/64.379ms, median
  ~2.1× exact source queries only. Not LiDAR or measured plant density.

## Actual gameplay gate held

The strict actual authored Highland legal mining fixture
`res://tests/open_grass_corner_cache_qa.gd` independently checks
authoritative height double equality, exact source seat/custom packet,
original caps and actual committed CPU root cohorts, strict solver tick
physical rows and complete pressure-atlas bytes, original near denied/add/
remove, plus READY versus moving profiling. The first actual heavy negative
baseline witnessed 17,272 committed source root heights and exact physical
seats in nine actual launch cells, 83 unique exact corners and source seat/
custom SHA
`a6e8266be075316dd29399eaf43b67288dd0e5c3a32ee0d6fe17c68bcc74a0b9`.
Then the shared local host killed both separate baseline and candidate
Godot runs (exit137) due to memory contention before the full final
result. Raw incomplete logs retained. No actual cache-positive full
gameplay, full pressure/atlas parity, stable near, real GPU framebuffer or
gaming frame-time claim. Require independent meaningful complete local
replay and actual native visual output before integration; Web and other
profile ownership/fallback checks remain held. Do not retry memory-heavy
runs concurrently with other lanes or dispatch a new hosted job by itself.

## Later full actual local replay (positive gate now green; renderer held)

When shared local memory recovered, one carefully monitored exact source
cache-positive **full actual authored Highland mining replay** completed
31/31. Lowest monitored available memory4,623,528 KiB; no OOM or retry.
Compare existing independently verified exact original local full clock
negative/positive raw and exact official native full clock run52335980541:
all36 actual active solver physical rows exact, whole RGBA atlas
`41c4e2a8b594860ca0bc03cce46b97f21a9ba54a4e69a2edc51e5da955c88b51`
and page index
`b792079e8cf8b366b07d5b0072582c04fa41ae12c90347f1ca8be37f051d79c8`
byte identical; actual1552 contacts/1508 stamps, real recovery .257466835856262
and 65-global-frame pause state unchanged. Actual four committed 8m CPU
root cohorts exactly match the existing original cache-off profiling route,
zero near denied/add/remove and original geometry caps. Actual17,272
committed root heights/physical seats exact to authoritative height doubles,
same prior source packet SHA a6e8266b..., and 623,845 actual visual root
queries reuse17,882 unique per-cell exact corners.

Same actual shared local host CPU profiling **READY** source records
7.155s→3.567s (284,457 generated records each), total prime sync
8.027s→4.245s; **moving matching tick170** source-record aggregate
1.349s/46,104 records→.657s/46,166 (62 different planning records due
time-budget scheduling; actual physical state and close committed cohort
identical). Max moving incremental stable sync in sampled window
590→333ms. Full candidate moving plus long actual recovery cumulative
sync4.346s, 340,614 planned records/326,516 submitted group instances.
No equivalent timed full-recovery profiling baseline; do not compare this
aggregate with short baseline as a speedup. Actual query/CPU improvement,
but **333ms still not real-time frame performance on this shared host**.
Local headless source/full gameplay gate now green against the existing
verified raw baseline, not actual cache-enabled native renderer readback
or gaming GPU. Source branch remains held from integration pending direct
actual native/Web visual and performance qualification and any required
composition tests. No new hosted job by this branch.
