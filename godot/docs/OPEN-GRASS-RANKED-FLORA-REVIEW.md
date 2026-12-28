# Exact optional legacy flora rank-prefix — source-only review

Parent `0d2aabe5cdc7979b91d5d440155ba80ee9254423` is the held exact
habitat/corner cache candidate. This branch is separate from the formal
release. No new assets, workflow, shader, vegetation density, physical
contact, root positions, source class, actual exclusion, fade, LOD or
geometry reservations/caps. Option `--open-grass-ranked-flora`; explicit
`--no-open-grass-ranked-flora`, parent negative and legacy stream disable
the new option (older parent negative handling is separate). Only actual
known immutable authored Irish/Highland and named loaded Irish with the
matching source landcover can use it. Other source owners fail back to the
original. The original regular/core/close legacy path is unchanged.

## Why simple pruning would be wrong, and exact prefix proof

OpenGrass still calls the entire old grouped-flora pipeline for layers 0
and 1 to retain only roles 5/6 (actual fern/heather). Legacy detail first
generates all 22×22 candidate positions with one deterministic RNG sequence,
acceptance by original source terrain/normal/landcover/clear/wood/density,
then keeps up to 360 native/280 low-budget rows by rank. It excludes exact
sparse core positions (every fourth of 22 in each dimension: at most 36),
then keeps 185 native/95 low-budget by rank, then filters role 5/6.
Dropping any of the other accepted roles before this cutoff changes the
selection; they compete for the same rank limit. The current optional
implementation therefore:

- consumes all original RNG draws in the original order, including
  selector and all the unused candidate values;
- establishes all exact ranks and positions are unique; any tie falls back
  completely to the old detail plan (sort tie behavior preserved);
- uses the exact original cached sparse accepted core position dictionary;
- sorts all candidate ranks before source acceptance. Under uniqueness,
  even worst-case removed core count + detail limit is only 221 native
  or 131 low, both below the old inner caps. Thus the original final rank
  selection is precisely the first 185/95 accepted non-core candidates;
- evaluates the same source eligibility for each visited candidate, counts
  **all accepted non-core roles**, and stops only at the unchanged cap;
- materializes only retained fern/heather packets. Their old base role
  and factor are unconditionally overridden by the same fern/heather
  predicates and exact factor math; legacy grass/turf detail noise and
  transformation would produce discarded rows only.
- retains identical packet fields and rank order. Original and candidate use
  shared numerical inner/outer cap constants so a future cap change cannot
  silently invalidate the bound. Candidate refuses the shortcut if the
  actual core count plus outer limit exceeds the inner cap.

Optional diagnostics report source candidates, actual terrain queries,
accepted non-core detail and retained flora in nonfallback cells,
plus fallback count. Core production is the same in both arms. Fallback
cells are not counted in the nonfallback work counters.

## Local actual source packet gate

`godot --headless --path godot --script res://tests/open_grass_ranked_flora_source_qa.gd`.
Actual configured source owners and exact source terrain/landcover checks;
35 cells each around prior observed launch areas and a second real-source
lower altitude area. Explicit fixed clear/wood **test fixture** samples
exercise the original exclusion and grove functions; no claim that these
are actual loaded scene object placements. Actual natural RNG
rank/position-tie cells [114,-40] (Highland) and [8,-4] (Irish) each entered
the old exact fallback in both profiles. No forced fake RNG or fixture
override of actual source acceptance. All exact retained dictionaries
(role, p, pose, color, wet, patch, cover, grove, rank and order) equal,
1,089 Highland and 83 named Irish retained rows in total, including both
fern and heather Highland and fern in Irish.

| Actual source CPU profile | Original tier2 post-inner cap | Original final detail rows | Discarded nonflora rows | Retained | Old candidate visits / new nonfallback + fallback | Old / new ms |
|---|---:|---:|---:|---:|---:|---:|
| Authored Highland native | 10,798 | 6,455 | 5,741 | 714 | 16,940 / 10,404 + 484 | 707 / 508 |
| Authored Highland low | 9,439 | 3,325 | 2,950 | 375 | 16,940 / 5,397 + 484 | 742 / 435 |
| Named Irish native | 10,450 | 6,475 | 6,417 | 58 | 16,940 / 10,551 + 484 | 363 / 223 |
| Named Irish low | 9,722 | 3,325 | 3,300 | 25 | 16,940 / 5,451 + 484 | 253 / 156 |

Source-only legacy plan timing includes the unchanged sparse core work in
both arms, but not OpenGrass independent blade generation, loaded stream,
renderer, frame-time or GPU. The old tier2 post-inner count is a lower
bound on materialized old tuples before truncation, not a count of
physical scene objects. Candidate source visits omit the pure RNG/rank
prepass; all 484 candidates per nonfallback cell still consume RNG.
Exit0; no warnings or script errors on final source gate. The original
discarded detail proportions are about 89% Highland and 99% Irish. This
shortcut does not change visual output by construction/source packet test.

## Next actual acceptance

Keep this source-only held, no native or Web footage supplied. Full future
actual scene gameplay A/B: same source actual live exclusions/wood,
legacy fallback details and exact root cohorts, merged independent blade
packets, stream residency, unchanged near zero denial/add/remove, source
cap/LOD/atlas/physics parity, READY and moving timing, native and Web
actual framebuffer proof. The previous exact corner cache full local
candidate still had 333ms worst incremental; these narrower source
benchmarks cannot predict a playable frame rate. Further CPU budget must
be profiled separately for independent blade candidate loops (RNG/noise/
interpolation), exact height cache and sorting/grouping, then actual GPU
draw time/VRAM/native and Compatibility density. Do not reduce root
density/near priority to make performance look better. Photographed
natural blade morphology and material pressure retention remain separate
visual review candidates, not claimed accepted here.
