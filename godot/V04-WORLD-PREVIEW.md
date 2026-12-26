# Optional combined world preview

Run the normal next-generation game with the existing career save and one
explicit opt-in argument:

```sh
godot --path godot -- --v04-world-preview
```

This does not change the usual project or released game default. It does not
grant a stage, tire, score, or stars. Earned stage selection and ordinary
release controls continue to work through the existing career runtime.

The profile currently selects:

- Ireland: authored regional terrain, habitat-matched landcover, corrected
  directional horizon, source botanical ground and the additional mature woodland groves.
- Highland: authored regional terrain, habitat-matched landcover including
  the continuous terrain-light normal field, source heather/bracken/grass and mature woodland groves.
- Dolomite: fictional Strata regional massif with alpine surface/landscape.
- Caldera: fictional eroded radial massif with its existing geometry,
  lithofacies material, refined fictional lava art and vetted expedition target layout.
- Swiss: actual geographic stage with 2 m surveyed detail in the supported
  local pilot, existing valley and mature vegetation, realistic village
  treatment and the independently verified real SwissALTI3D exterior terrain with
  zero-offset surveyed 3D town skyline. Original 10 m survey fallback remains
  outside the playable detail pilot. Exterior terrain and skyline are scenery
  only, not gameplay obstacles.
- Everest: existing full-scale geographic DEM scene.

The shared `WorldPreviewProfile` keeps default selection centralized and
future art increments can be added **after** individual QA. No global
1 m dense geometry, optional Terrain3D extension or atmosphere pilot is
enabled here. Existing per-stage dense defaults (e.g. eroded Caldera) are
unchanged. Native/Compatibility selection and plugin fallback remain as
before, and CLI captures are not a new export default.

Existing explicit single-feature flags without the profile keep the same
behavior. Explicit alternate variants `--dolomite-radial`, `--regional-caldera`
or `--caldera-radial` override the profile's alternate selection; with
explicit both variants, historical priority is retained. For a profile flag
`--NAME`, `--no-NAME` disables the profile feature (including a conflicting
positive flag); existing baseline material/visual options are retained.
The profile intentionally does not include unfinished opt-in work, including
Schlern/Petz photo-led cliff detail (now integrated as an explicit desktop-only
pilot, with the original fictional fallback retained in Web exports), and the
ropy/radiance lava flags while their visual gates remain open. See
[reference photographs and acceptance criteria](docs/DOLOMITE-PHOTO-ACCEPTANCE.md).

Actual scene test (the fixture supplies read-only prior eligibility solely
to visit all stages; it awards no synthetic stage clears):
```sh
godot --headless --path godot --fixed-fps 120 \
  --script res://tests/world_preview_profile_qa.gd -- \
  --v04-world-preview --low-quality --trace=/tmp/world-preview-profile.jsonl
```
Headless mode tests actual Jolt support and launch/lifecycle, not rendered
frame quality or real GPU performance. Each stage's natural full-gate and
visual evidence remains independently documented.

## Verified exact candidate

Godot 4.8 headless, native engine (no optional Terrain3D install required),
non-capture ordinary project entrypoint, low-quality art profile:
**102 assertions passed, 0 failures, exit 0**. Six actual legal launches
and three independent real Jolt terrain-support rays per stage were sampled.
Maximum actual ray/triangle altitude error 0.000087901 m. Observed real
unsteered movement after 36 physics ticks:

| Stage | Actual observed travel | Current far camera |
|---|---:|---:|
| Irish | 3.435 m | 4154.3 m |
| Highland | 3.457 m | 4500.0 m |
| Dolomite Strata | 3.427 m | 9683.5 m |
| Eroded Caldera | 3.629 m | 8000.0 m |
| Swiss | 2.972 m | actual geographic director |
| Everest | 2.972 m | actual geographic director |

The first integrated run revealed a real Everest return bug: the ordinary
garage loaded its recommended stage 4, immediately deferred a new Swiss
scene handoff, and then attempted to open a garage already removed from
the active scene tree. The scoped correction selects the nearest ordinary
regional staging scene (Caldera) only when returning from a geographic
scene to a return stage that would immediately redirect to real Swiss.
Legacy capture return behavior without true Swiss remains unchanged.

Retest confirms both actual Swiss/Everest returns reach visible ordinary
garage, preserve the same runtime and prior award data, permit selecting
Ireland, and persistent Main Menu actually opens/pauses then resumes that
same scene. No synthetic clearance is claimed: the fixture supplies prior
earned-history eligibility in memory, then uses ordinary launch and reset
or geographic return to abandon each short solver sample without awarding
a result. It deliberately does not replace prior verified long natural
stage playtests.

No-profile default gameplay regression: 6/6 assertions, real default
12 m/s starter release hit B0-LIGHT-01 for score 315, actual struck tray
and collision disappear. Independent regional landcover flag regression:
20/20 assertions, identical full-map field values and actual bound native
and web texture maps/mipmaps; no physical height changes.

Note: explicit `--no-true-scale-swiss` and `--no-true-scale-everest` only
remove the preview's capture-mode bridge flags. The already-existing
ordinary next-generation geographic scene handoffs remain normal behavior.

## Subsequent integration checkpoints

- Eight integrated ecology/lava/profile suites: **178 assertions**, 8/8 suites, exit 0. The independent physical/thermal terminal signatures for baseline, first and refined lava matched exactly.
- Native true exterior SwissALTI3D candidate independently passed 14 terrain/skyline geometry checks, 11 natural route checks and 6 prior skyline checks. Subsequent integrated QA is pending.
- Explicit preview WebAssembly build independently passed actual Chromium WebGL2 READY/launch/impact/garage/reset smoke after removing an unsupported static RenderingDevice reference. Stable default full terminal gate passed in actual Chromium: three genuine hits, 612 points, supported natural zero-speed rest, 3-second countdown and READY. The newest combined export remains a separate gate.

- Subsequent exact root integration of the real Swiss exterior plus unified profile passed **142 checks across four suites**, including all 11 natural route checks.
