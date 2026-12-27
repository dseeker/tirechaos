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
| Additional standalone minigames and special true-scale controllers | Separate cameras | Shared visual-only adapter, actual 13/13 native mode pairs on follow-on branch | Same explicit reduced optics adapter; exported core path tested, per-mode Web capture still pending |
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

## Verified hosted evidence (27 December 2026 UTC)

- Core runtime `f9a246c093571042871edee681dfa95f5a6e916a`: actual import clean, custom optics 16/16, existing targeted registry 4/4 (97 assertions, 2 trace validations). Run [52123829526](https://github.com/dseeker/tirechaos/actions/runs/52123829526), artifact `cinema-optics-headless` 17982295442. Actual exported Chromium WebGL L off/on/off under same running world and launch, 14.935 m enabled and 21.993 m disabled, genuine first-hit at 40.989 m/314 score/one distinct hit; actual preview reset; artifact 17982032577. Smoke only, not terminal career gate.
- Native corrected actual staged crate [52125217635](https://github.com/dseeker/tirechaos/actions/runs/52125217635), actual eligible approach (not an ordinary whole-stage release): 411 points, actual six displaced crate panels framed and original tire framed, genuine moving-impact camera at .528 real seconds and actual 25 dust/32 chips burst. Same frozen physics/camera/physical optics on/off; 720×405 Forward+ software images plus labelled source-sun diagnostic. Artifact17982871285. Initial wrapper failures retained, not counted as passes.
- Actual 960×540 high-scene native ordinary rolling pair at 12.275 m, original world-preview release, matched physics and camera. Full natural native run timed out on the software host before first contact/drone; preserve partial raw artifact17982652216, never call this a full natural completion. Bounded actual software follow-up keeps the same legal route and physical geometry.
- Actual [source-light diagnostic 52126213374](https://github.com/dseeker/tirechaos/actions/runs/52126213374), artifact17982199213: same real stage sky, same frozen 28 mm f/9 physical hyperfocal exposure, projected clear Jolt sun3/3, source-patch display luma1.0 at pixel659,158 of 960×540. Radial/CA held constant. Ghost-only addition changed 37,061 pixels upward by >1, mean positive .30889/255; lit contamination only 4,817 pixels, mean positive .04678/255. Identical repeat no-dirt noise had 1 positive pixel >1 and mean .02078/255. No frame synthesis. Diagnostic sky view is explicitly not gameplay.
- [Shared adapter mode gate 52125822171](https://github.com/dseeker/tirechaos/actions/runs/52125822171) actual source `04dc44c0c9d2597ff44f01ef2e7916f16904ec61`: 16/16 optics and 7/7 mode policy gates; 10/10 existing mode/lighting/physics registries, 668 assertions, 2 trace validations. All 13 native software pairs actual legal launch/moving tire, real C/L input, continuous same-pose camera/body/score, reduce motion and Performance clearing. These are early moving-shot pairs, not full runs or universal impact captures. See mode-review doc for actual artifacts.

These are software-host technical evidence, not final scene-art or target-hardware performance acceptance. Actual source scenery and photographic comparison remain independent visual work.
