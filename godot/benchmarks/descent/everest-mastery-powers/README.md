# Stage 6 equipped mastery powers

Independent next-iteration branch, not deployed v0.2.0. Stage6 uses the original
authoritative CareerRuntime token, does not grant historical medals, and carries
one actual spent charge/assisted flag across repeated throws in the same stage.
First checkpoint: TIME SLOW (Q, 5 unscaled seconds, 0.35 engine factor), SIZE +
or SIZE − (1.65 or 0.62 linear scale, physical collision envelope, mass cubed,
annular inertia fifth power, carcass geometry/deformer/seat). Only earned
mastery or practice equip permitted. All other powers and five special variants
remain explicitly unavailable at this checkpoint, never silently dropped.

`godot --headless --path godot --fixed-fps 120 -s res://tests/everest_mastery_powers_qa.gd`
on Godot 4.8, Jolt, 34/34 assertions. Real natural 105.23kg earned tractor 90°
10m/s time-slow descent reached valley with 4261.56m actual path, 20 distinct
solver contacts, 9445 score, 3-star mastery result, assistance flag true.
Only prior five mastery/all clean medals were explicitly seeded in fixture RAM.
No score or contact injection. Separate controlled boundary probes validate
no off-map award, automatic frozen READY, one charge across retry, correct
size mutation and consistent physics, navigation and explicit reset restoring
time scale. No native visual acceptance claim.

## Second checkpoint: remaining three consumables

- Ghost Tire: first actual cylinder/target overlap uses a swept shape check,
  excludes only actual target body collision (terrain unchanged), restores
  after the full carcass clears a 22cm margin for four consecutive ticks.
  Stream retirement removes exceptions before freeing their Jolt bodies. No
  phantom points. Natural release phased exactly one target, then scored 17
  actual solver hits for 8245 with 3904.97m path; normal resting silver Mastery.
- Magnetize: Q real 5-second simulated field within 11m, actual finite-mass
  steel expedition crates only in magnet-equipped mode, paired equal/opposite
  forces; rocks and ice unaffected. No force-only scoring. Natural release
  activated near one eligible steel crate, seven real hits for 3295, missed
  actual 8-hit/4000 gate and received no medal. This is a legitimate failure.
- Tire Cluster: two actual matching rigid bodies with original cylinder,
  annular inertia, real mass/compound, ±3° headings and side separation.
  Actual Jolt solver contact evidence from each uses one shared unique target
  ledger; target and terrain streaming follows actual positions plus predictive
  tiles, maximum 18 collision tiles including snow fronts. Bodies retire at
  primary run completion/off-map. Actual 90° release generated 15 distinct
  companion hits out of 20 total, 9145 points, real silver Mastery; 215.91m
  maximum separation, 9 physical terrain tiles and 99 resident targets peak.

Run:
```
godot --headless --path godot --fixed-fps 120 -s res://tests/everest_ghost_magnet_qa.gd
godot --headless --path godot --fixed-fps 120 -s res://tests/everest_cluster_qa.gd
```
11/11 ghost/magnet and 7/7 cluster assertions, no errors. Natural, no physical
position or ledger injection, prior-history RAM only. All five consumables
(now six selectable choices because size has +/-) are implemented. The five
special variants (Ice Studs, Flaming, Sticky, Spring, Rocket) remain
explicitly unavailable in Stage6 and are not silently discarded or awarded.
Ghost currently phases targets only (not real terrain), magnet changes crate
appearance into steel equipment, and companions do not continue scoring after
the primary tire stops; these are intentional bounded game mechanics.

## Clean regression after all five consumables

Unmodified `res://tests/everest_nextgen_stage_qa.gd` passed 21/21 on
combined source. The previous earned unassisted 90° tractor route preserved
the exact 1978.03m path, 10 genuine hits, 4775 score, 4 snow releases,
11246/11246 correct camera frames, normal resting silver, and the same
earned Monster award. Off-map fail/automatic retry unchanged.
