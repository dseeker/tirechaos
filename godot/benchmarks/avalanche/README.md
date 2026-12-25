# Tire Storm Avalanche MVP (historical checkpoint)

For the later five-region expansion, real game-pulse barrels and persistent
local results, see [regional benchmark](regions/README.md).

Open `res://scenes/avalanche.tscn`; the campaign integration is a separate
menu/scene-selection change. This is the original brief's flagship mode,
built as a separate game loop rather than extending ordinary single-tire scoring.

## Play

- Click the planning grid to place a domino (2 budget), crate (6), or barrel
  (10). A translucent valid/invalid placement ghost, 1.5 m grid, and 100-point
  budget prevent overlapping/over-budget plans. Right-click removes. Q/E
  rotates the prop, Left/Right orbit the camera, mouse wheel zooms.
- Example builds 31 sites (98/100 budget). Clear, save, and reload local
  layout commands are available. Loading validates the version, bounds,
  costs, count and finite numbers before changing anything.
- Five-tire preview is an actual physical release, followed by reset of
  targets/position and budget. Preview score is separate and does not
  contaminate the full run.
- Choose 100, 300, or experimental 500 tires; wave (10/s), dump (all
  at once), or V-formation (48/s with offset), countdown, then release.
  All tires are real pooled Jolt rigid bodies and collide with each other,
  targets and ground. Shared hollow carcass meshes use 32-ring LOD;
  dimensions are ±20%, spin and yaw are seeded variations.
- Real direct contacts score once. Causal chain propagation from physically
  moving targets and high-energy crate fragments earns 2x, 5x, or 10x
  based on chain depth. Results apply 75%/90% coverage tiers, preparation
  efficiency, and style achievements. Barrels presently tumble physically,
  not explode. Crates break into two actual rigid-body halves at >=4 m/s;
  each fragment inherits the scored crate's causal identity.
- Director tracks the leading storm, cuts to impact position, and records
  a bounded recent/high-scoring transform clip for 0.45x playback (native
  only; actual physical results remain unchanged during playback).
- Save/reload plan, preview, reset, change release pattern and count,
  and revisit campaign from the action bar/F9.

## Automated physical verification (Godot 4.8/Jolt, 120 Hz)

Four actual natural releases in headless Godot with no score or velocity
injection. All exited 0; **116 feature assertions passed** (31 each in
100-tire runs with preview, 27 each for 300/500). All JSONL validators
passed finite positions, physical release count, causal chain ancestry,
one-score-per-target, exact multiplier and score arithmetic.

| Run | Actual peak bodies (tires) | Hit sites / 31 | Chain hits | Crate halves | Reached field | Score |
|---|---:|---:|---:|---:|---:|---:|
| Dump 100 | 100 | 30 | 13 | 10 | 99 | 4181 |
| Wave 100 | 100 | 28 | 15 | 6 | 100 | 4363 |
| V-formation 300 | 300 | 30 | 16 | 10 | 300 | 4363 |
| Dump 500 | 500 | 29 | 14 | 10 | 406 | 3939 |

In this concurrent shared cloud CPU test, 500 tire simulation ran 26.08
simulated seconds in 11.89 wall seconds with average measured game-script
step cost 524 μs (measures script, not Jolt solver or renderer). This is
**not** a desktop GPU frame-rate benchmark; native rendering/quality and
500-tire interactive frame rate remain real-hardware acceptance tasks.

Run from the Godot directory:

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --fixed-fps 120 --script tests/avalanche_qa.gd -- --storm-count=100 --storm-pattern=1 --trace=/tmp/avalanche.jsonl
python tests/validate_avalanche_trace.py /tmp/avalanche.jsonl
```

Repeat with 100/0 (wave), 300/2 (V-formation), and 500/1 (dump).
Native representative frames: `tests/avalanche_views.gd` runs the actual
100-tire dump through the scene and records planning, release, hit/chain,
results, and highlight replay. Run with `--capture-dir=/tmp/storm-views`
and a real graphical display.

## Deliberate MVP cuts / remaining original brief

The industrial Yard is the first reusable level. Its actual platform
physics match rendered terrain; HDRI and material maps reuse licensed
project CC0 assets documented in `assets/ASSET-SOURCES.md`.
Urban, mountain, beach, cosmic maps, spiral release, explosive barrel
chain mechanics, dramatic particles/audio, better object variety, refined
per-body visual LODs, real-GPU 500-body performance, saved highlight export,
share codes/online leaders and polished production menus remain outstanding.
The five-tire preview is a layout probe, not a promise of full-wave
trajectory. Scoring currently models a site being physically **hit**,
not the claim that every impacted prop is visibly destroyed. Announced
achievements are local results, not persistent online achievements.
