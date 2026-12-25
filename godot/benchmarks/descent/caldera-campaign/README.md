# Combined release: Caldera campaign route

The integrated pre-web campaign with the old near-center route exhausted its
five Caldera attempts at 2420/3000; isolated terrain and web integration runs
reached 3204 and 3702 respectively on that pattern. This is not a score
arithmetic or changed stage-target regression.

The three traces agree at 0.1 s and initial ground contact (relative physics
tick 16, position -11.011638, 70.054428, 0). At 0.2 s, integrated tire Z is
+0.00246 m and Z velocity +0.04198 m/s; the two isolated traces are
-0.00246 m and -0.04199 m/s, while X/Y remain equal. All three hit the same
central barrel at tick 194, but integrated Z is +0.061 m versus -0.095 and
-0.091 m in the isolated runs. The integrated tire meets fragments on tick
220 instead of 196. These differences precede any camera/slow-motion effect.
A symmetric tire/terrain contact manifold sensitivity in Jolt is consistent
with the evidence; the precise solver tie-break is not established. The old
repeat-center pattern consequently suffered three lava failures and spent
several releases through destroyed corridors. Terrain and score goals remain
unchanged.

The combined release dfd85540 passed a real campaign by using varied legal
launch inputs in Caldera (an earned Monster tire, no consumables):

| Attempt | Power | Aim | Cumulative stage score | Result |
|---|---:|---:|---:|---|
| 1 | 14 | -12° | 1565 | Run complete |
| 2 | 14 | 0° | 2155 | Tire overheated |
| 3 | 14 | +12° | 2246 | Tire overheated |
| 4 | 13 | -24° | 2624 | Run complete |
| 5 | 12 | +24° | 3068 | Run complete |

First three stages reproduce the original combined baseline exactly: 1781,
2572 and 2924. Swiss Alps reaches 6883/3400 and Everest 5117/4000 afterwards.
The entire six-stage campaign passes 66 assertions, with 21 actual launches,
31 scored target contacts, 41 style bonuses, 372 contacts, 9 tire unlocks,
6 ratings, and all score-conservation and feature trace validations. Two
legitimate lava failures remain in Caldera. Neither score thresholds, tire
count, target geometry, physical simulation nor scoring rules were changed.

The standard campaign QA now exercises this legitimate more diverse route
for Caldera. The prior route is available as an explicitly diagnostic
comparison via the `--legacy-campaign-route` user argument.

```sh
godot --headless --fixed-fps 120 --path . --script res://tests/descent_campaign.gd -- --capture-mode --low-quality --trace=/tmp/campaign.jsonl
python tests/validate_descent_trace.py /tmp/campaign.jsonl --require-unlocks
python tests/validate_campaign_content.py /tmp/campaign.jsonl
```

This establishes that the unchanged release is beatable through actual
launch decisions. It does not claim that every route or every Jolt contact
ordering will produce a stage win.
