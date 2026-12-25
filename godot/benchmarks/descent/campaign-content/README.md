# Campaign powerups, trick shots and bonus missions

Godot 4.8/Jolt, 120 Hz, desktop-first. The five **consumable powers** are
separate from the ten permanent earned tire classes. Intro-stage Time Slow
and Ghost are starter allowances; reaching stage 2 earns Size Mutator, stage 3
Cluster, and stage 4 Magnetize. Every reached stage grants one charge of each
available type; practice grants one of all types. A normal retry preserves
spent charges; restarting the whole stage resets its score and allowance.
No paid functionality. Select the power in the launch panel, then launch;
press Q to activate the selected timed power during the run. Only one
consumable may be used per shot. Both size options share one charge.

- Tire Cluster: actual simultaneous launch of the main tire and two separate
  Jolt bodies with their own cylinder colliders, mass, carcass meshes, spin and
  slightly diverging headings. Real companion contact scores through the chain
  path, so targets still score once. Pause, finish and replay use the existing
  debris transforms; previous companions are removed on retry.
- Time Slow: actual 0.35x simulation factor for exactly 5 unscaled seconds
  (paused clock stops; existing cinematic 0.3x remains higher priority).
  Does not force a cinematic camera or continuous steering.
- Size Mutator: launch with 1.65x or 0.62x radius/width and volume-based mass
  (Standard 20kg becomes 89.84kg or 4.77kg), matching physical cylinder and
  mesh. Surface contact, water, aerial detection, tread traces and special
  tire radius use effective dimensions. Existing carcass generator unchanged.
- Magnetize: real range-limited equal/opposite Jolt forces on nearby loose
  metal canisters and debris for 5 simulated seconds. Loose canisters are
  physical individual scenic bodies, no free score; their impacts may chain.
  Intact fixed obstacles/animal proxies are not pulled or scored by activation.
- Ghost Tire: real collision exceptions for all eligible obstacles at launch
  while retaining terrain collision. Swept collider-overlap query detects the
  first obstacle, then restores every other obstacle. The phased body is
  restored only after margin-clearance for consecutive ticks. No points for
  phasing or delayed collision; a subsequent actual approach collides normally.

Physical optional flank ramps and two hoop gates per stage encourage route
selection without replacing the open terrain. Actual whole-tire swept crossing
inside hoop aperture awards 250 points once per stage; contact with physical
ramp and airborne escape awards 180; real deflection >20 degrees plus subsequent
direct target hit within 2.5 seconds awards 120. Optional T timing-release meter
has a 15%-wide center window and gives 120 points for precise launch timing.
These are real game events; local probe positions explicitly staged where
needed (ricochet probe stages second approach after real wall collision).

The current six mountains keep their original score thresholds/route progression.
New stage-specific third-star bonus condition: Ireland 3 target hits/no powers;
Highlands a skill shot; Dolomites two landed jumps; Caldera ≥65m/no lava exposure;
Swiss two skips; Everest ≥80 km/h and ≥95m. A second-star still uses the existing
115% threshold; a mission-complete second-star result upgrades to three. Every
attempt logs mission progress; earned ratings persist via existing config.
The pure legacy rating helper remains available for compatibility.

**QA:** 43 content probe assertions passed incl. actual companion hit, physical
size, 5s clock, magnet displacement, first ghost no score and restored future
collision, real hoop/ramp/ricochet, timing, bonus mission and no refill on retry.
222 regression assertions passed: 60 campaign (all six stages, ten tire unlocks
and persistent ratings), 19 controls, 23 garage/powers, 13 extreme (Swiss/Everest
and lava), 78 playtest, 29 living-world. Trace validators prove power capacity,
score invariants, mission predicates, timing and genuine physics events.

Not yet complete: the original 50+ level design, boss stages, explosive barrels,
domino-specific structures and weighted switches/openable paths remain
separate roadmap items, not disguised as implemented. Magnet currently moves
actual loose physical objects/debris, not anchored scenery; Cluster sides use
same selected class mass/material but no independent rare tire abilities.
No native rendering QA in this concurrent workstream; headless physics and
trace validation only.
