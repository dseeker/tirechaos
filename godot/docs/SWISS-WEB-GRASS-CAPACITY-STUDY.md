# Swiss Web grass capacity study — no production change

Independent test/docs-only branch from native source review
`a7d08bf0ac6b714d4196e2bd342099488d3468fc`. This branch adds no
runtime flag, cap change, shader, terrain/physics, source asset, renderer,
release or registry change. Native option remains unrelated; actual
low/Web continues exact original 600-instance path.

## Actual source constraint, not a rendered claim

Existing SwissLandmarks low-Web CPU plan uses 16/10/4 deterministic
attempts by 16m/28m cell-center distance, 6m cells, 37m root window and
600 instance cap. The 22m radius is the shader's nominal full-visible
distance if actual eye were at ring center, not a measured eye/frustum.
True gameplay camera-vs-tire offset and terrain detail residency need
separate actual browser QA.

`godot --headless --path godot --script res://tests/swiss_low_capacity_source_study.gd`.
Uses actual existing Swiss national 10m DTM, exact existing original
four authored pond beds and actual reduced source grass mesh, no loaded
world building/target clearance or physics run. At both lower banks and
two meadow/valley source areas, 24 source centers and 20 independent
movements (same center/shift cases as previous source overlap QA), plus
24 sequential route transitions (the same precomputed center states
in closed sequences). Explicit low CPU-density method, not actual Web
export. Exact duplicated source generation is independently checked
against every actual original ordered 600-root source packet array,
including seeds, source eligibility, identity and pose. Symbolic stable
world IDs are original 6m cell coordinates plus original RNG candidate
index. All24 original ordered source plans match.

Uncapped diagnostic canonical field (16 existing near-prefix root
attempts in cells <28m, original 4 farther) gives:

| Actual source count across 24 centers | Min | Median | Max |
|---|---:|---:|---:|
| Original ≤12m | 130 | 171.5 | 189 |
| Canonical ≤12m | 130 | 171.5 | 189 |
| Original ≤22m | 364 | 481 | 501 |
| Canonical ≤22m | 454 | 586 | 619 |
| Full diagnostic ≤37m | 952 | 1074.5 | 1169 |
| Exact union original whole ring + canonical≤22m | 670 | 704.5 | 725 |

The full canonical 22m field alone exceeds current600 cap in five
source centers; worst lower pond bank [4400,515] requires619, old501.
Even preserving the entire original 600 ring **plus** the canonical
22m field exceeds600 at all24, max725. This is a concrete capacity
impossibility witness. No prioritization can hold every one of these
roots at600 without dropping some source-established population.

## Nonshipping capacity-aware study

Preserve all original current ≤22m roots, then actual previous selected
stable IDs in the shared previous/current nominal22m footprint
(deterministic distance priority / stable world-ID tie-break), then
remaining canonical visible roots by stable world cell:index ID, then
remaining original farther rows. Do not invent, rescale or move roots.
This is source study selection only, not a replacement runtime.

| Candidate cap | Actual selected count | Canonical22 roots missing at 24 isolated centers | Original whole-ring roots missing (24-center sum) | Independent shared22 (common/lost/gained/changed) | Sequential shared22 (common/lost/gained/changed) |
|---|---:|---:|---:|---:|---:|
| 600 | 600 | 41 | 2,439 | 6,657/0/0/0 | 6,655/0/16/0 |
| 640 | 640 | 0 | 1,520 | 6,657/0/0/0 | 6,671/0/0/0 |
| 736 | 670–725 | 0 | 0 | 6,657/0/0/0 | 6,671/0/0/0 |
| 768 | 670–725 | 0 | 0 | 6,657/0/0/0 | 6,671/0/0/0 |

Every studied cap retains all original current ≤12/22m roots and
shared≤12m 857 common/zero changes in independent movements. At600
the persistent-ID strategy avoids loss of prior shared visible roots
in these cases, but cannot preserve every canonical visible root
and drops thousands of old farther rows across all sample centers;
16 additions remain during sequential movement. Therefore this is
**not** a qualified full no-pop or unchanged-population improvement.
At640 no sampled shared22 churn remains, but original farther rows
would be removed (and real eye/transition quality unknown).
736 is a small rounded headroom above the observed union maximum725
that preserves all original source rows plus the visible canonical
set across these samples; 768 provides no additional observed benefit.
This is a candidate for actual browser performance/eye acceptance,
not an approved runtime cap.

## Source work and theoretical upload budget

The actual existing reduced Swiss grass mesh has **50 faces**. Transform-
only MultiMesh 3D original layout has 12 float32 transform components
(48 bytes nominal per instance), no custom color data. The following
is a source primitive/byte estimate, not actual VRAM or GPU draw timing:

| Budget | Source faces submitted upper bound | Nominal transform payload |
|---|---:|---:|
| Existing600 | 30,000 | 28,800 bytes |
| Candidate640 | 32,000 | 30,720 bytes |
| Proposal736 | 36,800 | 35,328 bytes |
| Largest sampled selected725 | 36,250 | 34,800 bytes |

736 increases cap by136 (+22.7%), at most +6,800 triangles and +6,528
raw transform bytes / +136 individual original-style setter calls
per atomic upload. Two CPU pose arrays also have +13,056 raw transform
component bytes at full capacity, not GDScript container or renderer
allocation overhead. Actual mesh draw/alpha overdraw/mips/shader cost,
JS/WebGL memory and uploads/driver behavior still need measurement.
Godot source references: 
[MultiMesh](https://docs.godotengine.org/en/4.8/classes/class_multimesh.html),
[RenderingServer buffer layout](https://docs.godotengine.org/en/4.8/classes/class_renderingserver.html#class-renderingserver-method-multimesh-set-buffer).

The diagnostic two-pass source enumeration median original24.30ms
plus full pool42.23ms on shared local CPU; capacity-ID selection 1.34ms
median for736. Exact one-pass union study preserves every original
ordered packet, canonical-visible dictionary and union of both at all24
centers. It shares original deterministic source evaluation and
continues only to the 28m protected cell-center envelope after old600
complete; skips expensive source queries for candidates not in original
old plan and beyond conservative 22m+.01m source position margin
(actual transformed root still tested at22m). No approximation of source
terrain or actual root poses. The .01m margin is scoped to these source
coordinates; future runtime bound must prove it across actual map/
source precision and survey-patch detail.

Actual one-pass median28.25ms vs original24.30ms (+16% in this local
source-only test), worst39.34ms, 799–965 actual source eligibility
queries and 1,072–1,120 RNG candidates per union source plan. The
existing production ring planner is sliced and uploads atomically; the
study does not establish actual frame latency, FPS or performance
on low-end laptop/browser. This shows a feasible source plan shape
for further review, not a runtime integration.

## Next actual browser acceptance

- Keep native stable prefix and original low600 unchanged until a
  separate approved browser experiment. Qualify 736 vs600 with actual
  runtime stream slices/latency/VRAM, shader/draw/overdraw and FPS
  on representative devices; preserve source population and physical
  owners. Reject if real performance or visible continuity unacceptable.
- Actual tire and eye movement, lower pond banks/valley, active true
  terrain survey detail, live actual house/target clearance, root seats,
  full visible and outer-faded cohorts, no bare ring/floating grass, real
  water/collision and same physics traces. Test additional full map
  source centers before choosing any cap (725 here is observed, not a
  universal maximum guarantee).
- If increased bounded budget is unacceptable, keep current low path or
  review two-stratum stable core/detail with actual visual crossfade/
  residency; never remove existing close population or call 600
  hysteresis alone solved. A new cap must remain reversible/default off.

Final actual source study raw retained in
`godot/docs/evidence/SWISS-LOW-CAPACITY-SOURCE-2026-12-28.log`,
SHA `d1acdab0787784a27848248e437258ad84975073284cb8fcabed47afc8f1106d`.
Exit0, exact original and single-pass all24, observations valid, no
script warnings/errors. No hosted job, native rendering or Web export.
