# Actual static-impact camera anchoring review

For an immovable scenery contact, the origin of a long StaticBody3D (wall,
rock structure, etc.) is not necessarily the actual solver hit point. Use
the exact accepted collision point as the initial anchor. Preserve original
weighted camera focus on genuine moving bodies and released fragments.
Smoothly release the fixed contact anchor over .35–1.35 seconds, accelerated
only when actual rebound separation warrants it; converge on the physical
tire rather than zooming away to keep a now-distant immovable wall in shot.
Retain existing four-second clock, slow factor, handoff, terrain avoidance,
real tire envelope framing and user camera/reduced-motion policy.
No tire, target, contact, force, score, input, or physics time-scale logic changes.

## Verified native matched actual game take

- Candidate capture exact 5fa216d1401877f24a7636e87bd0d7210b93b727 from
  measured Irish Dingle source wall branch 58dc0eb39e07d797e40af2e655159be96d57d9f7,
  workflow 52135829115, artifact 17986188639 SHA256
  36effefc2ede7c72cbd12edf63cc5fd0687c7bd7f7e8595c7d45def34e29f050.
- Actual ordinary legal SUV 14 m/s, source wall angle 169.2°, read-only
  development practice. Genuine Shape12 Jolt source wall hit 302.19 Ns
  at 0.28333 simulation seconds, rebound vertical 7.426 m/s, unchanged
  accepted score/actual contacts. No staged body position, velocity, target,
  contact or score injection. Same previous native physical route capture
  run 52133032674 artifact 17984759547.
- Native actual 135 consecutive 1280×720 H.264 frames at 30fps, 4.5s, full
  decode. Entire per-frame body position and velocity exact zero delta,
  score and simulation time identical. Across 59 actual middle orbit
  frames median camera-to-tire distance 10.303 m → 2.431 m, median
  projected tire diameter 707.6 px, independent oriented whole-tire
  viewport margin ≥ 0.0785. Earlier tire tiny/high under HUD; new genuine
  close rotating rebound visible.
- Actual comparison baseline retains original gameplay HUD; candidate
  capture hides CanvasLayers except optics for press footage. These
  presentation-only fixture and private fixed-clock changes are not
  present in this production branch. Gameplay HUD safe-space/layout
  remains a separate visual UX acceptance check.
- Unit geometry fixture: exact contact despite offset static body origin,
  smooth tire-only release and preserved weighted moving-body target.
  Natural actual starter contact 11/11 assertions. Actual heavy moving
  crate and whole-tire cadence/handoff 13/13, min whole-tire margin
  0.07741, zero blanket focal-length reduction. No fake motion/events.

Actual static comparison was software Vulkan Forward+; no hardware
performance claim. Native source wall gameplay acceptance and Web
release tests remain separate; this review branch does not change
release/version/workflow settings or source map assets.

Geometry QA:
```sh
godot --headless --path godot --script tests/impact_static_anchor_qa.gd
```
