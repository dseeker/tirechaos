# Next-gen career powers / equipped variants — independent playable branch

The existing opt-in `res://scenes/descent_next_gen.tscn` now uses one earned equip slot in launch controls. Clean career never grants or activates an equip, even after mastery. Earned cars (mini car and up) can equip one ability only in mastery or practice. The first launch locks the real tire and selected equip for the entire stage attempt; normal retries do not refill a stage consumable or allow switching powers. Restarting/reloading a mountain builds a new stage/score and charge. Passive variants remain armed for each launch (rocket fuel once per launch). The existing legacy scene retains its original tire types, allowance, buttons and scoring.

## Physics integration

- Time Slow: actual unscaled five-second 0.35× simulation clock; Q activates, pause/replay blocks, normal clock restored.
- Ghost Tire: first actual swept obstacle phases, then physical collision is restored after clearance. Terrain remains collidable.
- Size Mutator +/−: one shared stage charge; correct real cylinder, nominal inflated outer and bead radii, width, all wall/tread depth dimensions, actual cubic mass scale, fifth-power annular inertia scale, real hollow career mesh and bead contact deformation, camera and material resize. No substitution of legacy tire model. Extreme legendary size mutation has not yet been physically balanced.
- Cluster: two actual matching-mass/inertia rigid companions plus primary, use actual release velocity and real contacts; the modern target yield gate checks companion mass, momentum and approach energy. Secondary target hits retain legacy chain scoring semantics. Primary and equipped companion tires use the finite-mass prop budget; actual companion wildlife collisions also use equal/opposite mass-coupled impulse and retain primary chase camera.
- Magnetize: Q activates five simulated seconds of equal/opposite forces on real loose debris; not fixed scenery.
- Ice Studs: the previously implemented low-drag/slide variant is layered over a real base carcass. Actual ice friction multiplier 0.16 and damping .018/.025; powder multiplier 0.58. These are fictional game-response parameters, not a physical safety claim for actual studded tires.
- Flaming: actual wood contact enables animated ember burn-out and disables fully burned fragments. Existing fire visual effects remain original.
- Sticky: real debris contact increases solver mass and adds visible scraps, bounded +18 kg; next-gen also increases actual annular inertia for attached point-mass approximation, conserves local angular momentum, and resolves inelastic payload capture before the remaining finite debris impulse.
- Spring: actual falling terrain contact applies bounded rebound impulse and higher bounce coefficient.
- Rocket: B or Q when equipped, one genuine airborne impulse per launch. Grounded boost denied.

`CareerRuntime` snapshots exact stable tire/ability ID, size direction/choice and career mode at verified `begin_attempt` token. Every effect reads the immutable active snapshot, not any legacy tire index. `CampaignPowerups` sanitizes stage stock at launch, has independent spent latch, and refuses direct legacy consume paths in clean/unearned/wrong-mode launches; `TirePowers` resolves only the armed variant. Terminal career result records whether the equip was active/consumed that launch, including a spent-but-equipped retry. Passive equipped variants count as a powered launch for the clean-roll mission; concrete usage/impact events are emitted separately. Practice never records progression; mastery records never replace the clean medals or legacy save. Equipped variant changes only its stated effect (mass/dimensions remain the actual base until a real mutation or sticky pickup).

## Verification

Godot 4.8/Jolt, 120 Hz, actual project. The explicit test precondition seeds qualification using the state machine, **not** a claimed natural six-stage clean/mastery tour. Every subsequent ability test uses the real next-gen scene, actual rigid bodies, staged local approaches/airborne releases, actual field solver, verified launch token, actual gameplay scoring/result path. No injected score/target damage. A separate fixture in `career_runtime_qa.gd` tests a natural starter-tire clean clear.

```sh
godot --headless --path . --fixed-fps 120 --script tests/career_mastery_runtime_qa.gd -- --capture-mode --low-quality --trace=/tmp/mastery.jsonl
python tests/validate_career_mastery.py /tmp/mastery.jsonl --all-effects
godot --headless --path . --script tests/career_progress_qa.gd
godot --headless --path . --fixed-fps 120 --script tests/descent_garage.gd -- --capture-mode --low-quality
```

Verified dedicated mastery runtime **89/89 checks**, 13 actual verified attempts/results, **all ten concrete effect event types**, 388 trace records (12 equipped attempts, 11 used, one spent retry; actual secondary cow contact verified). Validator confirms each effect uses the same mode/stable tire/equip/serial as launch, no clean powers or forged stock, no stacked effects, exact size mass/inertia, actual force/impulse invariants, one charge, and practice/clean/mastery record separation. Pure progression **97/97**, legacy garage/variant simulation **23/23**, legacy campaign-content physics and scoring **45/45**. No native GPU frame claim. Legacy wildlife momentum regression is separately verified in the merged integration benchmark. The career scene remains opt-in and separate from the published Ireland candidate. Full natural mastery-tour and all extreme legendary tire/ability combinations are not yet balanced; no changes to published release branch.
