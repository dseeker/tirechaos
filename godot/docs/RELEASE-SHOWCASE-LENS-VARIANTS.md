# Release showcase camera/lens variant source candidate (held)
 
This is a **separate source-only descendant** of the first exact current-release capture adapter. It adds no production script, shader, camera or asset changes. The first held hosted native run is separate; do not retrofit additional optics claims onto it. This candidate has not yet been parsed or rendered against the exact release, and requires independently verified source/physics/native review.
 
## Current executable scope: actual released Everest cameras
 
Separate full native takes (new raw directory each, same actual authored named target and staged preflight):
 
- `--camera formation-drone`: released C one time (actual public Everest input handler). 1× moving drone.
- `--camera skate`: released C three times, manual low Skate view. 1×. Subject/frame quality still gated; a low camera on a steep airborne take may legitimately reject.
- `--camera impact-orbit`: default automatic director, genuine Jolt target hit must actually trigger the production impact orbit and selective physical lens. No custom gameplay clock. Require actual 108–125 orbit frames, slowed time <= .35, return to 1×, selective actual focal >=45mm/aperture <=4.2, full-frame/contact and exact native frame/solver cadence. Software may legitimately reject because the released director uses real wall time. A later actual hardware capture is preferred; do not fake a 4-second orbit in the editor.
- `--require-sun`: require actual on-sensor projected real sun, actual clear geometry probes and nonzero actual native flare/dirt shader values. Do not manipulate sun transform, overlay or sky to pass; a cloudy/sensor-obscured shot may reject. Actual decoded editorial review must still confirm visible effect rather than an absent/imperceptible coefficient.
 
Example (source overlay must be separately reviewed and exact tag/ref verified): 
```bash
bash godot/tools/capture_release_showcase.sh --tag v0.4.5-preview \
 --commit a03888ca39db3a1d408dfcca55c02ece1f3dced8 \
 --out /absolute/new/skate-review --take everest-impact --camera skate --device software
```
 
## Actual readback, not desired settings
 
`showcase_lens_observer.gd` reads the real bound `lens_fringe.gdshader` material, actual visible CanvasLayer/rect, actual runtime uniform values, real light and occlusion-probe state, actual camera physical attributes and current production lens snapshot. No state writes. The exact v0.4.5 source shader uses a tiny **non-temporal**, native-only stable sensor grain branch when film grade is active (maximum nominal amplitude coefficient 0.007 × actual grade; not a measured visible raster grain level). It implements source-luminance-gated solar ghosts/halo/dirt: an active uniform does not establish a visible flare; actual decoded review must check. Physical depth of field is reported selective only with actual physical attrs and non-deep profile, focal >=45mm and aperture <=4.2. Wide physical lens does not imply bokeh. 
   
Per-frame `lens_effects` and aggregate six effect entries include implemented, active, source, actual observed value, active frame indices and explicit raster-visibility review requirement. The independent Python verifier checks actual per-frame/aggregate identities, camera path, exact 150 actual decoded PNG hashes, real named solver hit, and event/clock/frame sequence. Every effect can be implemented but inactive, and no quote of a requested flag is treated as actual effect evidence.
 
## Remaining scenery and coverage
 
The user's requested multi-camera coverage is broader than this first executable adapter. Build and independently test two separate natural actual moving shots per each environment: Industrial tutorial/yard (actual released camera options only), Irish Meadows, Highland, Dolomites, Caldera, Swiss Alps and Everest. For each, one genuine low Skate where available and one actual Formation Drone, with separate context-rich wide and real close impact/orbit detail if the event exists. Verify actual active camera name/position/orientation/focal and decoded image, not camera labels alone. Record genuine actual terrain/weather/assets, physical event or actual ongoing motion trace, and selected tire; no post-render crop, synthetic lens glows, duplicated action or false footage. The independent broader per-scene shot-plan/path-chooser lane will specify actual released routes and adapter support. A press-kit may include per-scenery paired takes; the short hero edit selects strong content, without implying every scene/camera proved from one shot.
 
This is not a finished trailer, not an actual render, not a released content change, and not approval for another hosted workflow.
