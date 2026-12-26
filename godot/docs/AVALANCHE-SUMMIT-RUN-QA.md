# Avalanche Mountain Summit Run (WIP, opt-in)

Exact parent ad494c7. `-- --avalanche-summit-run` only changes Mountain
Pass (map 2); all four other Avalanche maps and legacy Mountain Pass stay
unchanged when flag is off. No automatic hit camera, synthetic velocity,
time extension, speed multiplier, or rail. Normal C camera selection and
subsequent manual view persistence retained. Summit-only chase vertical
focus uses actual lead tire altitude for airborne readability. Other camera
positions remain the existing live player choices.

## Source and gameplay
- One exact physical triangle surface, 1,560m long × 360m wide at original
  3m vertex spacing. Actual launch x=-850m, bottom field x=0–540m, outer
  map boundary x=-960–600m; no forced side walls. Actual center release
  elevation 434.359m above x=0 valley floor. This is authored terrain,
  not a surveyed real mountain.
- First 330m launch region: broad ~32° gravity slope, integrated smooth
  grade transitions. Rough ~23° midsection with six staggered glacial
  moraine crests and broken asymmetric downhill ledges, 3.8–6m vertical
  drops embedded in the actual mesh. Actual lateral irregularity and
  slope variation, not scripted bouncing. Lower field ~7° plus relief
  for prolonged physical demolition. 105 fixed real model rock hulls;
  near-crest launch clear. Source-only summit air damping .035 linear /
  .10 angular **replace** world defaults (instead of additive combines),
  maintaining gravity1.0, original initial 3.0–5.6 m/s velocity, original
  tire masses, friction and bounce. This is explicit game physics tuning.
- Summit-only 270 budget and 75 individually purchased actual props in
  three terraces, 18 dominoes +4 crates +3 barrels per terrace. Real
  existing mode object mechanics/chain scoring retained. Separate local
  layout and score records (no migration of old records into new course).
  No new forced collisions. Existing upper legacy 100-budget still valid.
- Conservative 20Hz airtime/tilt telemetry in rough zone for first 100
  contact-monitored bodies; reported flight needs >.8m measured geometric
  clearance and no terrain contact. Orientation tilt threshold |axle.y|>.65.
  Section peak velocity across all active tires; no inference that peak is
  sustained average, and sampled flight can underestimate actual airtime.

## Actual preliminary Jolt probe

`godot --headless --path godot --fixed-fps 120 --disable-render-loop --script tests/avalanche_summit_probe.gd -- --avalanche-summit-run`

Isolated 180m-wide excerpt from exact authored heights with 12 actual
Jolt rolling tires, same 3-size stock radius/width/mass, gravity, friction,
bounce, normal randomized initial launch and explicit damping. No other
scenery or demolition targets, no game run/score claim yet. First smoother
crest candidate rejected: no clearance above .8m or tilt. Corrected
actual downhill ledges and air damping, independent of any favorite lane.
Actual corrected 5/5 Godot4.8 QA: exact real collider sample rays, release
434.359m, genuine peak speed 23.515m/s (84.65km/h) before rough, 32.760m/s
(117.94km/h) in rough, 28.475m/s (102.51km/h) in lower field; all 12
cleared >.8m true clearance, 5 actual axle tilts, peak ground clearance
9.127m, all 12 reached the physical lower field with first arrival 41.3s,
furthest x598.926. Wall simulation time 8.601s using fixed fps without
altering simulation timescale. These are isolated solver observations.

Full normal mode test `tests/avalanche_summit_qa.gd` prepared; pending
exclusive heavy lane. Requires real 100-tire natural outcome, all three
sections, >1.2km horizontal traversal, ≥10 unique hits, manual C preserved,
natural physical quiet/out-of-map result, actual terrain rays and metrics.
No visual capture or full mode acceptance yet.

## Full normal-mode actual Jolt proof (bc3e89e)

Normal game scene selected Mountain Pass, 75 real planned props / 270 budget,
actual 100-tire standard DUMP release and manual C formation camera, no
injected score or motion. All 18/18 assertions passed, process exit0.

| Actual observation | Result |
|---|---:|
| Natural finish | SETTLED, 139.942 s, 0 remaining motion |
| First/last scored contact | 42.917/78.283 s |
| Unique hits / planned | 28/75 |
| Chains / barrel bursts / fragments | 5 / 5 / 19 |
| Score / record | 1640 / isolated summit record saved |
| Arrivals at three zones | 86 / 68 / 53 |
| Furthest horizontal x | 608.102 m (1458.102 m from release) |
| Max acceleration/rough/field speed | 32.417 / 35.344 / 27.824 m/s |
| Same speeds | 116.70 / 127.24 / 100.17 km/h |
| Sampled airborne / tumbled | 100 / 74 |
| Peak ground clearance / sampled flight | 20.098 m / 4.85 s |
| Actual physics script avg / max | 4.310 ms / 101.358 ms |
| Simulation wall time / process wall time | 98.364 s / 115.663 s |

First process used a partial local import cache: source-matching actual target
GLB/texture paths loaded with UID-fallback warnings, 19 audio samples not
imported at startup (57 load error lines). The actual physics/camera/score
assertions passed, no script errors. Audio imports restored to private cache
after startup for a future clean traced repeat; no audio or visual/gpu
acceptance claimed. The initial result log and isolated record are preserved
unedited. Full clean trace should rerun on an exclusive lane with
`--trace=/tmp/avalanche-summit.jsonl` and actual imported resources, plus
native real visual review. Actual solver result is genuine, not synthetic.
