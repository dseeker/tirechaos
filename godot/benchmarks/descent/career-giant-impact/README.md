# Finite-mass direct impact and natural Everest giant run

Godot 4.8/Jolt, headless low graphics, 120 ticks/s. `godot --headless --path godot --fixed-fps 120 --script tests/career_giant_impact_qa.gd -- --low-quality --capture-mode`

**21 assertions, zero failures.** The fixture injects completed portfolio eligibility in memory solely to select the legendary tire. Gameplay then follows normal physics, launch controls and scoring. No imposed path, movement, collision, or bonus. The next-gen direct and equipped companion breakable prop paths use measured aggregate spawned fragment masses, finite-mass impact transfer, and momentum-neutral fragment scatter within lost translational energy. The merged regression reproduced the same unpowered giant route exactly. The AnimatableBody collision proxy is still simplified; the incoming vector is sampled from the live game. This is a budget-constrained gameplay approximation, not calibrated materials fracture or a complete energy-conserving angular contact solver. Equipped primary/companion collisions share this translation budget, with separate inelastic stationary-mass capture for Sticky. Ordinary legacy fragment-chain effects are still approximations; this is not calibrated angular fracture simulation.

- The five pure mass comparison fixtures at equal 10 m/s use 10kg fragments: 0.36kg tire rebounds at -1.776m/s; 4700kg tire continues at 9.974m/s, rather than both losing the same 24% speed.
- Actual 4,700kg tire contacted the Irish Meadows barrel, producing 9.64kg actual rigid fragments. Initial aggregate translational kinetic energy 21,887.27J, post-transfer 21,854.02J, momentum budget error 0.00196 N·s. Actual Jolt contacts occur thereafter; these values measure the handoff, not subsequent solver/fracture energy.
- Actual Everest centered 4m/s giant release traveled from (-12,155.16,0) to (207.03,11.51,3.47), reached the valley, actual elevation loss 143.65m, path length 287.84m, top velocity 21.43m/s (77.14km/h), airborne clearance 11.84m, max completed airtime 3.17s, peak observed solver normal impulse 299,851 N·s. Live score 9032, result passed. It demonstrates a natural legendary-size run, **not an organically earned unlock or full mastery campaign**.

See qa.txt for full observed results. Native graphics and user-GPU validation remain separate.

## Current geographic Stage 6 replacement (actual combined bridge fa2dd28)

The historical synthetic MountainWorld Everest fixture above is no longer the production Stage 6 test. The current career_giant_impact_qa.gd retains the pure momentum and translation-budget assertions and actual Irish giant prop contact, then instantiates the actual EverestNextGenStage geographic controller.

**32 assertions, 0 failures** with the real Stage6 dependencies fd94664 / dc5ac0b / 9e4b105 and bridge ba9f1c81, exact combined QA snapshot fa2dd28. Run:

    godot --headless --path godot --fixed-fps 120 --script tests/career_giant_impact_qa.gd -- --capture-mode --low-quality

Explicit prior-history fixture is read-only and injects **eligibility only** (clean/mastery medals and qualifying mining records). It does not seed an ultra-mining Everest record. The selected true tire is 4,700kg, 4.029m OD, annular inertia estimate, no equipment, no aerodynamic experiment. First genuine 4m/s launch at 90° uses existing actual Stage6 launch, terrain, finite target collisions, gravity, snow, and ledger. No imposed path, motion, teleporting mid-run, score, or reward. Optional test switch --giant-headings accepts comma-separated valid aim inputs for investigating additional natural routes; default 90,120,180, and real Stage6 score/hits carry on ordinary retry. First launch succeeded so no retries needed.

Actual results:
- Original sampled DEM summit 8736.64m elevation, end center 6203.20m elevation, actual geographic VALLEY REACHED. Maximum summit-relative elevation loss 2533.44m, tire path 4252.66m, final world position (3196.15,1203.20,-201.15) in 5000m datum.
- Peak speed 39.16 m/s (140.98km/h), actual normal-impulse telemetry max 53,968.47 N·s, angular speed max 15.58 rad/s, maximum above-nominal-radius clearance 8.52m, longest continuous clearance >0.45m interval 22.17s (terrain-relative estimator, not a direct measurement of contact-free ballistic airtime).
- 49 distinct actual target collision IDs, 22,295 score with exact physical hit + ledger reward event sum, 15 actual snow avalanche releases, active terrain tile peak 9 (bound 14), active target residency observed peak 111. Existing 8 hit / 4000 score gate and normal/valley success rules unchanged; actual earned ultra per-tire mastery result 3 stars and clear. Prior eligibility medals are fixture data, not a claim of organically earning the ultra.
- Pure and actual Irish finite-mass budget assertions preserved (actual smaller hit-driven era Irish target 0.18kg aggregate fragments; initial 42,810.30J → 42,809.08J translational handoff and 0.0 N·s reported momentum residual).
- This verifies one natural run on the combined headless actual geographic controller, not exhaustive route balance, visual GPU or production performance. See geographic-qa.txt for exact raw outputs including every hit ID and new per-tire record.
