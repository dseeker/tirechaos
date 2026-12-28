# Held actual native snow plume witness, no render claim

Original official run 52375857518 / job 162003565481 / artifact 18084666168
remains RED. Exact raw ZIP SHA256
89b5f4cf31b5abc741a8e4307e5f84fde795980412ebeb5a0a578f57ad393354.
All 150 native PNGs decoded and were distinct, 600 advancing ticks, 5s real
fixed-cadence. Pair visibility 82/111 below 80%, unrelated to this witness.
The 21 old plume resource rows had emitting=false; actual images 135–149
show powder-like cloud. Neither proves strict live visible plume. The original
run and old source are unmodified. Art and full pair envelope await separate
reviews; do not activate any workflow from this branch.

Godot 4.8 official GPUParticles3D reference:
https://docs.godotengine.org/en/4.8/classes/class_gpuparticles3d.html
The one-shot emitting bit is birth state, not the active particle count or
finished state. Capture AABB is a real renderer observation, but empty GPU
particles can still have mesh padding: actual observed longest extent must
exceed two draw-mesh longest extents by >.05m. Convert actual local bounds
through the emitter global transform; clip projected bounds to viewport.
Require tracked one-shot lifetime, observed first tick/frame and finished
signal; bind the actual 190-particle release plume to the independent
snow_avalanche_release solver trace, +0..4 ticks and origin <=.6m. Require
same native postdraw process/physics IDs and >=2 distinct decoded 720p raw
PNGs. This establishes candidate live visible bounds, NOT pixel appearance.
Review the actual raw ROI frames visually. No relaxing the original strict
close/full/paired/LOS/clock/physical criteria.

Optional independent frozen replay: add --snow-plume-frozen-replay to the
separate actual staged native take invocation, fresh capture directory. It
runs the same legally staged real surveyed target and actual physical
contact until qualifying live 190-particle slab plume, then freezes actual
SceneTree and emitter speed only, captures A visible / off / A restored.
Each arm has 12 equal process+postdraw settle cycles, exact tire, actual
target and snow chunk transforms and velocities, camera transform/FOV/optic,
score/hits/time/snow state snapshot, same live AABB before/after and restore
tree pause, emitter visibility/speed. No movement, score or pose edits
during the three arm observation. Fail on any mismatch. It's a separate
replay, NOT within the 150-frame moving take and never a marketing clip.
The separate source.json includes exact source pin, actual runtime JSONL hash,
named swept route and postdraw plume observation. Independent verifier binds
real target hit/release and actual raw PNG hashes, requires repeat-confirmed
ROI delta above A/A noise (>=3x and >=2 mean), >=16 repeat-confirmed pixels,
and no global outside-ROI change beyond repeat noise. Human review still
required. Actual GPU culling or paused renderer may prevent a repeatable
AABB/draw, in which case reject, never replace frame or loosen threshold.

Standalone source validation only: Godot4.8 --check-only parser passes for
both helper and stage; actual headless native request rejects RC2 before
render. Independent verifier on exact original red raw rejects insufficient
new live witness rows. No new PNG, render, workflow, runtime particle or
terrain changes. No claim that a GPU A/off/A actually ran. New pair envelope
and target/material candidates not integrated into this QA source.
