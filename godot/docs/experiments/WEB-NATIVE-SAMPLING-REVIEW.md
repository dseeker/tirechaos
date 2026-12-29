# Web native sampling review (held, default off)
Base: public v0.4.4-preview 15a0b5ebff14b8da39f59de5697b0ecbb8f35e71.

## Two different defects, two independent experiments
Actual Web default WebProfile installs projected ground shadows and suppresses hardware
directional/contact maps (including late biome changes). Consequently configured
1024 atlas, orthogonal directional mode, 35 m distance and fade belong only to the
explicit hardware-map comparison. Grass cutouts use .34/.42 alpha scissor thresholds;
much low-profile flora is not a shadow caster. Current High renders 80% of viewport
dimensions bilinearly, MSAA/TAA/screen AA disabled by PlayerSettings. Fine geometry/alpha
temporal shimmer is not necessarily a hardware shadow defect.

Held independent projected caster bounds source a24cb8358a3624f965891a233d24c8358a95940a
corrects rotation-dependent projected radial size. Actual small WebGL2 same-PCK test
old 1383 to 3011 pixels under pure spin with 4054 changed pixels; positive 1383 constant,
zero same-pose changed pixels, explicit negative byte-exact. Separate real native rolling
1020 physical frames exact, 20.497 m/540/two hits. No full-browser gameplay raster/performance
proof. This branch does not include that fix.

The present source experiment isolates High 80% to 100% native raster sampling only.
Launch with `?web-native-sampling-review=1` or `--web-native-sampling-review` on Web;
`?no-web-native-sampling-review=1` or `--no-web-native-sampling-review` wins over every
positive source. Native and the lower two Web profiles are untouched. No saved preference,
registry key, alpha/blend/shadow/physical changes or new AA algorithm. Rendered pixels
increase 56.25% at the same viewport; keep held until actual timing and temporal outcomes
are known. Removing a URL/launch switch and reloading restores existing High budget.
Existing explicit hardware-map opt-in and feature registry remain independent.

Primary Godot 4.8 references:
- [Renderer comparison](https://docs.godotengine.org/en/4.8/tutorials/rendering/renderers.html)
- [3D antialiasing](https://docs.godotengine.org/en/4.8/tutorials/3d/3d_antialiasing.html)
- [Resolution scaling](https://docs.godotengine.org/en/4.8/tutorials/3d/resolution_scaling.html)
- [Lights and shadows](https://docs.godotengine.org/en/4.8/tutorials/3d/lights_and_shadows.html)
Compatibility supports geometry MSAA/SSAA, not TAA, FXAA, SMAA, FSR2 or alpha-to-coverage.
PCSS belongs to Forward+. Do not advertise one of these unsupported algorithms.

## Source-only checks
Actual local native Godot headless policy + SubViewport: 34/34 (16 complete CLI/URL
precedence combinations, 12 actual platform/tier/option viewport property combinations,
clamping, no settings byte mutation, saved Balanced reload). Existing native
PlayerSettings suite 27/27 in default, explicit positive and explicit-negative fresh
profile arms; complete three logs SHA256 fc1931b5f64a3aacbf9d01ad63b9ef1b482d0aa235efd6a0f83b447cdd37a6bc.
This proves source/configuration separation, not WebGL raster or GPU FPS.

## Required actual same-PCK temporal and performance protocol before promotion
1. For each experiment separately export exact PCK and ordinary launcher; create
   fresh independent same-browser contexts stock, positive, and positive-plus-negative.
   Verify renderer/actual device, exact PCK SHA, canvas/output dimensions and viewport
   render scale/tier, saved settings hash and active shadow backend. No wrapper mock.
2. Projected circle experiment: real grass receiver and legal physical rolling caster;
   capture stationary world camera/caster center while real cylinder orientation samples
   change, then translated camera repeats identical source poses. Log world caster
   position/orientation/receiver normal, footprint area/centroid and per-pixel same-pose
   difference (lossless PNG, 60+ observed frames). Require stable area/center and no
   shadow disappearance, not simply hiding/blur. Stock and explicit negative match.
3. Native sampling experiment: real stock alpha-scissor grass/terrain and projected
   caster, separately fixed pose repeated-noise baseline and at least 60 observed
   subpixel camera steps with exact same world geometry, wind clock, lighting, draw
   dimensions, and simulation state. Align ROI to world coordinates, report framewise
   absolute luminance/chroma deviations, edge/occupied alpha coverage and retained
   detail separately for vegetation and projected shadows. Normalize against actual
   repeated-pose noise. Do not compare unmatched camera frames or count smoothing /
   removal of grass as improvement. Include repeatability and stock-negative exactness.
4. Full actual exported browser Irish/Highland legal inputs, rolling/impact/return;
   sample equal observed solver ticks/camera pose, caster IDs/backend and actual
   progress/contact/score/profile. Record rendered PNG sequences and actual frame
   clock/streaming count, no synthetic trajectory and no forced solver or score.
   Existing earned routes/saved OFF and native Compatibility/Forward+ must not regress.
5. On one identified same physical device/browser/driver and fixed camera/output,
   warm each arm equivalently, repeat counterbalanced stock/candidate/negative runs.
   Report actual render/frame intervals median/p95/p99, dropped/long frames, and
   WebGL timer GPU times if EXT_disjoint_timer_query_webgl2 is actually available
   and valid (discard disjoint results; otherwise report unavailable). Separate
   software-renderer diagnostic and physical device evidence. Require measurable
   temporal gain without exceeding the agreed stock frame/streaming budget; no
   hardware-performance claim from source checks or uninstrumented screenshots.
6. Only after independent acceptance consider a normal player feature-registry
   toggle with capability text, saved OFF and explicit negative preserved. Current
   other pending PlayerSettings/startup changes overlap this source; manually merge
   the small hunk, re-qualify, and do not wholesale replace that shared file.
