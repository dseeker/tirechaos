# Optional native Swiss stable meadow candidate prefix — source review

Isolated source-only child of `24ca0f6a87c42f3ddae623171f0cac0ca6354d2b`
(existing independent optional meadow padded RGB material). Separate
`--swiss-stable-grass-prefix` opt-in; explicit
`--no-swiss-stable-grass-prefix`, Swiss baseline valley/mature/visual,
non-mature source fallback and Web disable this option. The ordinary
unflagged source plan remains unchanged. No registry/release/workflow,
physical terrain/pond bed/target/tree/trunk/mesh/material/pressure or
stream-slice/upload/cap changes in this branch. Non-Web source profile
uses existing native 1,800-root cap, not a claim that every desktop
renderer can sustain desired frame rate.

## Actual cause and narrow candidate

SwissLandmarks original 6m cells have independently seeded source grass
candidate attempts 34/22/9 native, 16/10/4 Web according to cell-center
distances 16m and 28m. Candidate RNG sequence, geometry, exact current
source terrain eligibility and actual source root seats are deterministic.
However when a moving ring changes cell distance from 15m to 17m, roots
at candidate indices 22–33 are immediately excluded, even when within
the original nominal shader full visible 22m radius. Existing nearest
cell sort and fixed total 1,800/600 cap also cause outer allocations to
change. The source ring is generated around tire position, not actual
camera eye. Real rendered pop and survey-patch residency are still held.

For effective native option, retain the exact original *near* 34-attempt
prefix in cells with center distance <28m. A 6m cell's half-diagonal
~4.24m plus nominal 22m full-visible radius is <28m. Existing 28m+
outer prefix, 37m root distance, source density/chance, all exact
seed/position/scale/yaw draws, water/terrain/slope/building clearance,
mesh, wind/contact, shader fade, atomic ring replacement, original
1,800 cap, slice budgets and all physical owners are unchanged. Existing
closest cell allocation remains. This reuses additional existing-seed
root candidates in the middle stratum rather than reducing near
density or enlarging geometry budget. At same cap some farther original
roots can be displaced by the closer stable prefix; actual source density
counts and original roots inside 22m are what this local gate proves.

## Actual source QA

`godot --headless --path godot --script res://tests/swiss_stable_grass_prefix_source_qa.gd`.
Actual Swiss national 10m DTM and existing original authored four pond
bed definitions; original actual grass geometry and source planner, not
complete gameplay scene or actual GPU/browser. Existing lower pond
banks [4400,500], [2230,4570], east valley [4560,330], southwest meadow
[-3600,3360], with five ~15m movement directions each. 20 movements
per CPU profile, 24 original/new source centers per profile. No actual
loaded village/target collision/clearance; those remain in ordinary source
path unchanged. Not true camera-eye/frustum; shared 22m is nominal
full-visible if eye were at each ring center.

### Native actual source positive

| Shared root footprint | Original common / lost / gained / changed | Effective stable prefix |
|---|---:|---:|
| ≤12m from both source centers | 1,854 / 0 / 0 / 0 | 1,854 / 0 / 0 / 0 |
| ≤22m from both source centers | 11,103 / 1,273 / 1,117 / 0 | 14,154 / 0 / 0 / 0 |

All 24 same-center original roots within12m preserved, 8,704 common,
zero additions, removal or changed transform. Within22m, 24,121
original common roots (all original roots exactly retained), 5,022
additional existing-seed roots, zero removed/common changed. Density
count per center at22m increased 160–240; all 24 centers have no count
reduction at sampled radii12,22,32,37m. At32m a redistribution is visible
in source data: 33,303 common, 5,950 old farther roots removed,
9,870 new closer/ordinary seeded roots added; total density count
increase 68–375 per same-center check. At37m total delta0–164,
same1,800 hard instance cap, no increase above it. Zero wet/ineligible
roots in tested source plans, no geometry change.

Final shared local CPU *complete source planning loop* median53.97→54.05ms,
max101.47→137.61ms (host variance, earlier pass median65.58→63.37ms).
No throughput improvement or realtime claim; worst sampled time can
increase. Actual runtime uses unchanged 2.7ms/5-cell sliced planning
and asynchronous atomic completed ring update; actual slice, upload,
latency, VRAM and renderer timing still need independent validation.

### Exact default / explicit negative

`res://tests/swiss_grass_original_packet_probe.gd` supports the exact
original parent script and final candidate. Original parent capture
performed before candidate modifications; final default and explicit
positive+negative both produced the same 24 complete ordered pose packet
SHA/counts. All three raw logs byte-identical SHA
`156f5a5f77df6ee4acda6e55a7a2d128d7db8c14873d1565d754c2a5d9e632be`.
Final source QA old native packets again independently equal that
original parent capture. Low fallback all24 full ordered packet SHA,
counts and exact poses identical to old low CPU path.
No source shape, physical owner, mesh or cap changed.

### Rejected low/Web prefix experiment (preserved)

Initial source-only experiment also made 16-attempt prefix constant
inside28m for the low 600-root cap. Shared≤12m 857 common/zero changes
retained. Shared≤22m original 5,135 common /628 lost/551 gained
improved to 6,203 common/191 lost/235 gained, but NOT no-churn.
At 24 same-center ≤22m checks, 358 original roots removed despite
net1,840 count addition, and candidate count remained same cap.
Thus low option did not qualify, not integrated. Raw rejected source
evidence SHA
`06b0c0b4a71018cea2c7c2a16d2408f30d94cd14ce399cd0419a541fa01408e9`.
Final Web/low explicit fallback retains original attempts16/10/4, full
ordered source packets and existing original overlap churn exactly,
no hidden cap/density cut. Actual browser is not tested. Future low
capacity-aware design must preserve old close population and prove
stable visible roots, perhaps separate deterministic core/detail
allocation and actual fade rather than sudden whole-ring selection;
do not reduce density or simply report smaller loss.

Final strict actual-source QA pass raw SHA
`9ae5b6682fe139746e7b2488a39fe4e495830d524d9f41da33b78825f277cbd7`;
no warnings/errors. Use `godot/tools/verify_swiss_stable_grass_source.py`
with final raw, original, default and negative probe logs.

## Required actual visual/game gate before enabling

Matched exact native gameplay source at both lower ponds and valleys,
actual live target/building clearance, moving tire and actual eye,
wide and near chase/skate/drone, measured terrain survey microdetail
residency, actual grass root seats, old/current exact native body
physics/actual water/targets and source ownership, closest and full
visible eye cohorts and no actual visible pop. Check redistribution of
outer roots, nominal shader fade and continuous density into real PBR
meadow source, no bare circular ring. Same actual cap, mesh and
draw/slice/upload/VRAM/actual renderer timing; monitor complete ring
latency despite source median similar and worst variable. Compare
explicit negative/default exact original actual frame and existing
material flags independently. Web remains exact old path and separate
visual/capacity work. No full gameplay/native renderer, not photoreal
proof; no hosted job added.
