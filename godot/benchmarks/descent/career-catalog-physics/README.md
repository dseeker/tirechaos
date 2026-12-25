# Opt-in career physical scale fixture (Godot 4.8, Jolt, headless)

Run command:
```sh
godot --headless --path godot --fixed-fps 120 --script tests/career_catalog_physics_qa.gd -- --low-quality --capture-mode
```

**223 checks, 0 failures** with 15 real tire types. The test deliberately injects an eligible portfolio in memory ONLY so every model can be exercised without pretending to complete the career. It then uses the actual game scene, selects each tire, checks real rigid-body mass, annular inertia estimate, cylinder envelope dimensions, section-relative maximum deformation, protected real bead, clear launch support and projected actual tire framing. It launches by the normal launch path with true speed, aim, and angular velocity. No movement, score, or terrain is injected after launch. Runs are deliberately stopped after 150 physics ticks in the Irish fixture; three independent ultra mining runs use natural Everest geometry at -50°, 0°, +50° for 360 ticks. No completion or score claim follows from these short-contact fixtures.

Each row in measurements.csv is an actual runtime measurement, including pre-solver launch energy in joules computed from the commanded velocities and explicit Jolt inertia, momentum in N·s, maximum summed normal impulse from recorded solver contacts, contact ticks, peak speed/spin, deformation, projected launch frame height, actual start/end position and lateral travel. "Momentum_ns" refers to initial kg·m/s; not an applied impact impulse. Camera framing is engine projection of the bounding cylinder, not native visual validation.

Heavy releases are calibrated rather than pretending a 4.7 tonne carcass is thrown by hand: 7/5.5/4 m/s caps for quarry/mining/ultra mining classes. Actual ground-support seating samples the cylinder footprint in the chosen launch orientation; a clearance gap remains, without changing map or steering. Jolt's project-default 47.124 rad/s angular cap is explicitly respected at launch. A small carcass can enter slip instead of silently exceeding the solver limit; this remains a limitation for very high-RPM tires, and no global physics limit was changed for the legacy scene. Energy readout includes translational and approximate annular rotational energy.

Catalog corrections since first prototype: Trelleborg T900 7.50-16 pneumatic forklift (31.7 in OD, 8.7 in width, 70 lb bare tire, 24/32 in tread; see source URL in catalog) and Toyo 175/65R14 Observe GSi-6 product 149330 reference (17 lb, 11/32 in tread), independently authored original patterns rather than manufacturer visual assets.

Limits: short real-contact runs, not full Everest drops or multi-stage mastery clears; visual contact deformation is a rigid hybrid, not a fully deformable carcass solver, projectiles can still encounter existing terrain approximation, and legacy breakable prop response/chain physics require further mass-aware calibration. Artist/renderer/GPU validation separate. The original game/preview and save remain unchanged.

Combined next-gen mastery/physics rerun: all **223/223** checks passed. All numerical columns of the 18 measured rollout rows matched the original measurements within 1e-6 relative/absolute tolerance. The catalog fixture explicitly resets its stage loadout between independent launch cases; normal live stages still lock tire/equip after first shot.
