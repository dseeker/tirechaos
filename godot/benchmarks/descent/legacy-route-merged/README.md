# Merged legacy campaign: natural launch regression

Base `1c289a9` (new scenery-integrated next-preview branch). The old legacy end-to-end fixture repeatedly used the same near-center Caldera pathways and exhausted its five shots at 2,780/3,000. The fixture omitted the earlier verified legal varied Caldera release pattern from `726c191`. Reintroducing those actual user-selectable launches, using the Monster tire earned after Highland, clears the volcano again even with the integrated scenery. No changes to the game, stage goals, scoring, number of attempts, tire unlocks, positions, collision physics, targets or cumulative assertions. The QA explicitly uses the legacy scene rather than the next-gen hit-gated scene.

Godot 4.8/Jolt, 120 Hz, capture mode/low graphical quality:

```sh
godot --headless --path godot --fixed-fps 120 --script tests/descent_campaign.gd -- --capture-mode --low-quality --trace=/tmp/legacy-campaign.jsonl
python godot/tests/validate_descent_trace.py /tmp/legacy-campaign.jsonl --require-hero-return --require-unlocks
python godot/tests/validate_campaign_content.py /tmp/legacy-campaign.jsonl
```

**60 assertions passed, 0 failures**, plus both independent JSONL validators, 4,437 real events. All six stages reached, scores conserved cumulatively across stages, score/damage preserved across retries, stars recorded and only earned tire types unlocked in the original order. Each row shows actual launch controls `(tire, m/s, yaw°)` and resulting cumulative stage-score sequence:

| Mountain | Actual natural launches | Scores | Goal |
|---|---|---|---:|
| Irish Meadows | Standard 8/0, Standard 12/0, Standard 12/-6 | 276 → 837 → 1,331 | 1,100 |
| Highland Run | Standard 8/0, Standard 12/0 | 421 → 2,923 | 1,750 |
| Dolomite Descent | Standard 8/0, Monster 12/0, Monster 12/-6, Monster 12/+6 | 546 → 1,066 → 2,229 → 3,004 | 2,500 |
| Caldera Run | Monster 14/-12, Monster 14/0, Monster 14/+12, Monster 13/-24, Monster 12/+24 | 776 → 2,378 → 2,466 → 2,844 → **3,293** | 3,000 |
| Swiss Alps | Standard 8/0, Monster 12/0 | 2,293 → 3,514 | 3,400 |
| Everest | Standard 8/0, Monster 12/0 | 1,435 → 4,448 | 4,000 |

Caldera's third launch overheated after naturally adding a limited score; subsequent varied headings cleared on a normal stopped run as permitted by the original legacy game. No valley-finish requirement or new hit-gated rules introduced into this compatibility fixture. The current next-gen career has its separate hit-required advancement tests.

## Fresh hit-gated career sanity check on the same merged scenery

The next-gen scene was independently launched from a fresh captured profile using `career_default_launch_qa.gd` and `career_runtime_qa.gd`. No game-rule or terrain adjustments were needed.

- Default Space with no aim/power edits: 12.00 m/s real child bike, actual B0-LIGHT-01 starter tray breaks, one unique hit/315 points, mesh and collision removed. **6/6 assertions**.
- Natural first-stage fixture: five legal child-bike 13 m/s launches (0°, 0°, −6°, +6°, −6°), cumulative 458 → 635 → 801 → 971 → **1,251 / 1,100** and unique hits 2 → 3 → 4 → 5 → **6 / 3**. Four genuine 0.18kg tray breaks plus real shelter/target contacts. Final stopped run qualifies (one star), adult bike earned and physically spawns in Highlands. All score/career token/stage and unlock checks **23/23**. Independent hit/score/uniqueness validator passed 830 events. Best speed 47.10 km/h, best per-launch downhill travel 83.69m. The strong-score line remains 1,265, deliberately not softened for this route.

No basic first-stage design relaxation recommended; clean hit gates and original score goals remain intact. This is initial natural progression, not a claim that the full new clean/mastery tour has been naturally completed.
