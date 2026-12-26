# Caldera expedition site candidate (opt-in)

Enable only on the fictional eroded radial massif with `--caldera-eroded --caldera-expedition-targets`. Default behavior is unchanged. This branch is a level-design candidate; the original geometry, lava hazard, static arches, target IDs, catalog shape recipes, mass, break thresholds, score, clean career and true physical terminal states are untouched. It does not add a scripted launch lane or steer a tire.

## Layout

A separately seeded deterministic static site search samples each 45° octant and one independent distance band. Near bands 11.5–15.8m, 19–26m and 33–49m from the existing rim release; 6 outer bands from 145–1,820m from the crater, using the existing broad landscape catchment coordinates and lateral offset ±42m. The outer sites are independent opportunities, not a series of checkpoints. No trajectory, aim, speed, career ledger, player result, or test data appears in the layout generator. At most 72 planned sites (80 hard budget). A steep/wet/occupied site is rejected rather than moved into a tire path. No modifications to legacy `RegionalTargetCatalog` geometry or mass.

New sites use the existing ordinary `DescentTarget` aggregate of render meshes and actual compound layer-2 collision shapes. Ten unscaled equipment designs (12–105kg assembled estimate), including generator, equipment trolley, safety cabinet, battery cart, manifold, radiator and traffic cones. `B3-EXP-<band>-<octant>` is a stable separate ID, with unchanged normal destruction/contact evidence. Placement after original targets, fixed obstacles, arch family and distributed geology preserves their old recipe and IDs. Candidate footprints are sampled against these existing occupants, require dry lava distance >4m and minimum terrain normal y .73 near/.8 far. Exact physical grid support at all component vertices defines the seat, tilted to the local physical slope, limited base support spread to .24m; no submerged or suspended prop cheats. Visibility distances match the old catalog objects. This uses the existing finite-mass break response; the intact proxy is static until yield, not a real pre-impact rigid body. It is not a new physics solver.

## Headless layout verification

Run with Godot 4.8, isolated data directory:

```
godot --headless --path godot --fixed-fps 120 --script res://tests/caldera_expedition_layout_qa.gd -- --caldera-eroded --low-quality --capture-mode --caldera-expedition-targets
```

Remove the final opt-in flag for the exact no-flag comparison. Actual scene, stage eligibility only seeded for prior three cleared stages. On source e3fc950, 66 additional targets: 18 near, 48 outer. Six near octants have safe sites; two inward steep crater-facing octants deliberately reject every sampled seat. All eight outer octants and all nine bands have sites. Ten catalog types, minimum separation between added centers 7.278m, each actual shape/visual/mass parity; thirteen real Jolt layer-2 ray hits at local and remote samples. Six checks pass. No-flag 2/2 checks and identical original scene digests:

| Original population | Count | Stable within paired run digest |
|---|---:|---:|
| targets | 208 | 4126121096 |
| scanned rock placements | 196 | 2425731417 |
| editable arches | 8 | 3326677891 |

These are script-local same-engine hash comparisons, not source SHA checksums. No GL/native imagery claimed; real visual and GPU performance validation remain separate.

## Actual clean-career playtest

```
godot --headless --path godot --fixed-fps 120 --script res://tests/caldera_expedition_career_qa.gd -- --caldera-eroded --caldera-expedition-targets --low-quality --capture-mode --trace=/tmp/expedition-career.jsonl
```

Only prior stage eligibility is seeded; current stage starts at zero score/hits, using legal earned 9.98kg Performance Car tire. Fixture uses actual near equipment bearings observable from the release origin, ordinary aim/power sliders, normal maximum/80% speed, no forced movement, no injected collisions, no powers, no direct `_finish`. Score and distinct actual hit ledger carry across genuine rest and legal retries. Tests require the existing 3,000 points and six distinct hits. The full multi-launch result below is the clearance proof; layout verification alone is not sufficient.

### Verified full natural result (same source/flags)

Actual five max-power legal 14m/s slider launches, not staged tire positions. Every shot reached `RUN COMPLETE` via the existing physically supported 2.0083-second sustained rest gate; none were terminated by valley or timeout. Shots 2 and 3 reached the optional valley milestone and continued. The original source score/goal gates complete after fifth physical rest.

| Legal aim | Intended visible site | Real path m | Elapsed sim s | Cumulative score | Unique hits |
|---:|---|---:|---:|---:|---:|
| 176.4° | Field generator | 102.411 | 13.350 | 351 | 1 |
| 218.0° | Equipment trolley | 2166.172 | 197.842 | 2348 | 3 |
| 269.1° | Radiator stack | 2317.092 | 215.208 | 3268 | 4 |
| 319.9° | Fire watch cabinet | 16.715 | 4.292 | 3446 | 5 |
| 350.4° | Warning cones | 1632.532 | 169.408 | 5200 | 7 |

Total 6,234.922m; 22/22 actual game assertions. Existing goals 3,000 points / 6 unique hits exceeded, actual result `passed=true`, 2 earned stars and SUV unlocked. Five new equipment targets hit through actual `body_entered` contacts, plus original untouched solver-manifold carton IDs `B3-SITE-167` and `B3-SITE-023`. Independent `python godot/tests/validate_caldera_expedition_trace.py /tmp/expedition-career.jsonl` validates all five terminal witnesses, no armed/used ability or stock, direct expedition contact evidence, unique ledger equality and score continuity, 6/6 assertions. This is one reproducible legal progression through actual interactive stage control, not a guarantee of other launches or a claim that every target is easily reached. No screenshots/native rendering or hardware FPS were measured.
