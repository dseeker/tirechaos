# Cameraman optional formation drone prototype

## Source and boundaries
- [Cameraman](https://github.com/splatterfacegames/cameraman) exact
  `abfabd2dd07f2547b009dc0aabdbf643ecb4b6a2`, plugin.cfg version 0.2.0.
  Pure GDScript upstream describes Godot 4.4+ and a WebGL demo; this does not
  establish Tire Chaos compatibility or mature production status.
- The complete tracked `addons/cameraman` source and original 2026 MIT
  notice are preserved without source modifications. No upstream demo
  scenes, demo assets, test packages or site are imported. PIN.json lists
  every original git blob and SHA-256. Include both notice and pin in
  desktop and Web exports. No editor plugin or Cameraman output brain is
  enabled by default.
- [Phantom Camera](https://github.com/ramokz/phantom-camera) identifies an
  explicit AI/LLM-use prohibition alongside MIT; respect it: no source
  vendor, modifications or upstream submissions. [CineCam](https://github.com/PotatoGolden76/cinecam)
  provides a compact MIT virtual-camera/transition workflow;
  [DynamicCameraSystem](https://github.com/FilipLundby/DynamicCameraSystem)
  provides simple MIT follow/watch transitions. Neither is used. Cameraman
  offers a genuine composable orbit and screen composition pipeline with
  explicit world-space tracking, and RID-aware physics queries.
- Upstream deoccluder uses visibility rays; its camera_radius description
  is not proof of actual swept-sphere occlusion. We use its actual
  `CameramanPhysicsQueries.cast_shape_filtered` API as an extra camera
  travel guard, not a claim that a rendered tree's noncollider foliage is
  solved. Existing terrain/visibility paths stay in place.

## Prototype integration
`--camera-cameraman-formation` explicitly requests the alternative backend;
`--no-camera-cameraman-formation` wins, and reduced motion retains the
existing rig. Unflagged behavior remains the original FormationDrone.
No Camera3D or output brain is added. Only when the player has selected
the existing formation mode, the game's camera drives an actual upstream
CameramanCamera with a three-ring CameramanOrbitalFollow and
CameramanRotationComposer. The virtual anchor tracks the real tire
position in world space rather than its spin. Near, medium and elevated
passes are continuously composed. The game's existing real-time positional
smoothing, physical terrain margin and visibility/ray safeguards remain;
the actual upstream RID-aware sphere travel query adds a second visual
guard, and upstream AIM is evaluated again at the actual safe output
position. Optical settings and existing HUD remain the game's own.

Default Skate, fixed-height/true-size READY, normal chase, bounded impact
orbit/polar handoff, automatic Everest readability and manual C order are
unchanged. Explicit formation suppresses auto impact camera and slow
motion as before, including Avalanche. No physical body writes or scoring
changes, no plugin controller may steal another mode.

## Acceptance pending
- Original and opt-in same actual legal native launch, camera trace and
  true solver/body/score equality; actual manual formation backend samples,
  whole tire remains framed, physical camera sweep, terrain safety, actual
  captures with different composition and continuous excursions.
- Existing camera regressions and explicit reduced-motion/fallback tests,
  including all modes and Avalanche's no-hijack contract.
- Exported actual same-PCK browser manual C selection, both arms, real
  moving tire, actual backend samples, clear HUD. No native-only claim
  for Web and no hardware FPS guarantee. Keep optional until reviewed.
