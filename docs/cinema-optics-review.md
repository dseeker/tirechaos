# Cinema optics roadmap / visual acceptance (branch review)

This is the separate cinema lens pass on the v0.4.1 preview base. Do not equate implementation or a software-renderer screenshot with finished AAA art or a hardware performance claim.

## Godot and plugin audit

- [Godot 4.8 CameraAttributesPhysical](https://docs.godotengine.org/en/4.8/classes/class_cameraattributesphysical.html) and [physical camera units](https://docs.godotengine.org/en/4.8/tutorials/3d/physical_light_and_camera_units.html): focal length, aperture, focus, exposure and native DOF are already present in `cinematic_lens.gd`; keep the director's physical optics and replay state, not a second camera rig.
- [Phantom Camera upstream](https://github.com/ramokz/phantom-camera), [MIT license](https://github.com/ramokz/phantom-camera/blob/main/LICENSE): camera follow, damping, transitions, framing and spring-arm assistance. It does not provide the requested optical image formation. It would duplicate our existing tuned shot director and risk camera/impact regressions. No code copied or contribution made.
- [Compositor Lens Effects / Lens flare](https://godotengine.org/asset-library/asset/5292), MIT, listed for Godot 4.4+: an available renderer-compositor flare approach. [Godot 4.8 Compositor docs](https://docs.godotengine.org/en/4.8/tutorials/rendering/compositor.html) state that compositor effects are only available on Forward+/Mobile, not the existing Web Compatibility export. No third-party code or asset copied.
- [Godot custom post-processing](https://docs.godotengine.org/en/4.8/tutorials/shaders/custom_postprocessing.html) and [screen-reading shaders](https://docs.godotengine.org/en/4.8/tutorials/shaders/screen-reading_shaders.html) support a single full-screen scene read on CanvasLayer 0, before the existing HUD and settings layers. Our original shader uses this simpler, cross-renderer path. It is an optical approximation after tone mapping, not a measured physical lens PSF or HDR glare solver.

## Feature checklist and matrix

| Lens feature | At v0.4.1 | Forward+ native (High/Ultra) | Compatibility/Web |
| --- | --- | --- | --- |
| 24–80 mm physical focal profiles, logarithmic easing, diopter focus, constant stage EV, physical DOF | Existing, prior native optical and gameplay trace QA | Unchanged | Camera FOV remains; engine DOF unsupported |
| Actual automatic impacts, manual C, director, drone/formation, replay camera lens | Existing | Unchanged | Unchanged |
| Chromatic aberration | Tiny detail-only optional fringe; default off | Radial edge dispersion, limited on wide/detail, subject center stays clean | Explicit L, bounded lower strength |
| Lens distortion | Missing | Mild wide barrel / telephoto pincushion inverse radial model with safe overscan; no aim/placement distortion | Same reduced effect, default off |
| Direct-sun flare | Missing | Actual DirectionalLight projection; up to 3 Jolt geometry rays at 10 Hz; actual mapped terrain where known; screen-source bright pixel check; aperture-like ghosts, subtle halo and faint diffraction | One visibility ray, single modest ghost, default off |
| Lens dirt | Missing | Low-contrast static lens-plane contamination, visible only under direct-sun flare AND bright pixels; no permanent dirt | Omitted |
| Accessibility | Existing lens-strength slider and reduced-motion | L disables instantly, slider 0 disables, reduce motion disables; Performance tier disabled; Balanced reduced | Same controls; no cost when off |
| Avalanche | Existing user-selected camera views; no orbit stealing | Same optical pass outside planning/countdown; C behavior untouched | Explicit L only |
| Additional standalone minigames and special true-scale controllers | Separate cameras | Still need a dedicated integration and actual mode-by-mode visual/physics QA | Still pending |
| Real camera hardware effects | Missing | No shutter-dependent motion blur, optical breathing calibration, HDR sensor scattering, real measured lens coatings, exposure adaptation, anamorphic profiles or dirt texture photograph claim | Not claimed |

## Safety and verification

- Sun direction follows the stage's actual light node; no screen-fixed fake sun. Overcast broad lights suppress ghosts. Ray geometry blocks flares; source luma checks reduce false glare when the ray reaches bright sky. A visual-only distant horizon with no collision can remain a limitation, especially very bright terrain or clouds.
- Scene-only post pass sits below the UI, ignores mouse/focus, no input reshaping or physics writes. No change to existing shot director, collision body, score, EV, camera replay or slow-motion clock. Native default enabled at non-Performance tiers, Web default off. Actual launch/placement pointer geometry stays clean.
- `cinema_optics_qa.gd`: bounded optical parameters, actual directional-light projection, real Jolt blocker, broad-sun and off-screen suppression, accessibility / tier and reduced backend.
- `cinema_optics_native_views.gd`: actual in-game same-pose before/after framebuffer pairs; ordinary legal run, real accepted contact, real manual C drone. Separate staged eligible crate approach proves actual rigid panels / contact camera; source-sun diagnostic is deliberately not gameplay. Body position, velocity, spin, scoring and exact physical lens/camera pose frozen and compared for each pair.
- `test_web.py --lens-smoke`: actual exported WebGL game, native keyboard L off/on/off with read-only QA optics state and real first-hit/navigation smoke. This is not a full terminal campaign run.
- Existing camera physics, player settings and rendering regression must remain green; no branch promotion from a screenshot alone.

### Screenshot review, every candidate pair

1. Confirm actual game frame and renderer; distinguish legal run, staged genuine physics and diagnostic. Verify raw capture, hashes, source commit, identical paired state and camera pose.
2. Terrain detail and horizon: spot tiled/blurred/clipped or waxy textures, material transitions, missing source scenery, geometry mismatch; report separately instead of disguising with lens blur/dirt.
3. Actual tire contact, object displacement, visible physical fragments/particles, intact score and motion. No fake contact, forced finish or render-only debris claimed as physics.
4. Framing: tire and hit subject legible, motion/orbit not shielded by terrain, camera never behind terrain or trapping the player; drone still user-selected.
5. HUD text, controls and hit counters crisp, stable, unobstructed; no optical effect above HUD, no black borders or clipped lens warp.
6. Lens subtlety: center remains clean, edge dispersion bounded, mild profile-dependent curvature, flare disappears behind geometry/off-screen, no persistent dust, no blown highlights or washed-out whole-frame effect; compare both renderer modes. Reject excessive glare/blur, discuss what still looks artificial.
7. Do not infer actual hardware FPS from software rendering. Keep original screenshots and trace logs before making a final visual acceptance call.

The branch is not main or a released build. Record actual hosted results and remaining visual gaps when verified.
