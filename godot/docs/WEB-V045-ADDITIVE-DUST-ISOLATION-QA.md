# Held QA-only additive dust isolation, exact toy raster proof

Actual 52563333512 fixed inspection matrix remains RED: all 360 PNGs are
valid, all 120 body/inspection pose matches per arm, stock/negative have
same projected geometry but **all 60 moving negative PNGs differ**;
positive world geometry stability does not establish visible improvement.
The same current-world legal default route rested naturally at930.1715m,
score733, zero hits/audio. Full terminal strict hit gate failed, autoREADY
unobserved. See durable d23dbafdb094ca489779945ca5ddaf12c12d7578.
No host retry or release acceptance.

Exact 4.8 engine implementation at
https://github.com/godotengine/godot/blob/6b1d9928daae3867beddb1110a99468b4b09cf34/scene/3d/cpu_particles_3d.cpp
explains a confound: particle reset may reseed; fixed seed alone does not
remove render-delta simulation; fixed_fps still consumes render delta and
global coordinates use interpolated emitter transform. Actual default game
rolling dust uses CPUParticles3D, no explicit fixed seed. Do not force seed,
timer, visibility, particle restart or actual production emission. The
engine capture_aabb API mutates custom renderer AABB, so record only actual
configured visibility AABB (not a measured active particle AABB).

Explicit QA-only new mode
`?qa=1&temporal-review=inspection-dust-control&temporal-aligned-launch=1`
retains original actual gameplay and full shared-world inspection camera;
the original 120 full PNGs still contain the actual unchanged rolling dust.
A third additive same-world/same-pose viewport excludes only actual default
CPUParticles3D rolling dust render layer. No production default or settings,
physics, time, seed, particle simulation, visibility, emission, materials
or other objects altered. The unique unused layer20 is checked across actual
world visual instances, root/full camera still include it, extra excludes
only this bit, and actual dust layer restored on detach. Fail closed if
actual dust is absent, textured path active, unrelated layer user appears,
or camera/world/pose/render-budget identity differs. Record actual dust
seed, fixedFPS, fractional delta, speed scale, process delta, emitting/
processing, configured visibility AABB, position, actual layer/cull and
exact frame identity on all captured rows. The extra view starts one draw
before capture, with only 8 predeclared extra PNGs: READY and RUNNING
indices0,19,39,59. Original strict game camera and inspection aggregators
cannot accept the new mode as substitute. Separate raw diagnostic reports
full negative raw equality honestly, and extra differences separately; no
retrospective tolerance or masking to pass. Extra rendering adds workload,
not a performance witness.

Actual tiny source fixture `tools/test_web_dust_layer_isolation.py`:
11/11 native Godot4.8 actual API/viewport checks; actual tiny Web raster
14/14 using exact official run52563333512 exported engine files, verified
wasm sha ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0,
js sha c430d0e8fbfdbb756b1809ef7b5bb5a3131325ed100bd23c8ff9f353129bbd16.
Tiny PCK independently exported from its actual source (not game PCK);
Chrome for Testing headless shell151.0.7922.34 actual official archive
SHA3cfc2bd00d1bafcf8a68dc74c9c92bb7150ddc8d26ade948a776316e1cec4f14,
CRC checked. Actual WebGL2 Compatibility console exact Godot hash.
Three original actual toy PNGs and raw result retained:
- gameplay actual red dust552 pixels, unrelated green552; PNG sha5c2d25231e1cb4d3405c06e2e1fe8924e7e5c613d094b1cf64f2fd327b970d28
- full inspection actual red156, green156; PNG shad7efbdc03688a4ccfe9637e5e58a0a6e41bf690564140d866c59b7023c3aacbe
- additional same-world same-pose actual red0, unchanged green156; PNG shab3f4591d41051f80702d7610ae8e8020b5db485c7b07a64d195bc9d6f52c5198
- raw actual result JSON shaf99eea73643969d6ee61fb4f53590d1a070f4a11d760876fd42266b318ac194f
Independent full/extra actual decoded 96x96 raster exactly156 pixels differ;
every differing pixel is red original dust; every other pixel exactly
unchanged. This is actual toy layer isolation, **not gameplay particle
appearance, actual game terrain, full game Web render or flicker proof**.
Original actual observer parser/public input independent camera fixture16/16;
Python synthetic/unit43/43. Full actual game parser/route/raster unexecuted
for this new mode. No hosted run, no promotion, no quality acceptance.

Independent actual tiny rerun with direct browser canvas WebGL2 context
witness (not a hosted/gameplay retry): exact actual Chrome151.0.7922.34,
ANGLE Vulkan SwiftShader driver, real WebGL2 version; 14/14 again.
All three original PNG SHA-256 values reproduced exactly; actual full-extra
156 differences, every difference original red dust, unchanged remainder.
Second raw actual direct-device result JSON SHA-256
ec228da5e219ff21509651f776dabda8f61839d890e5cf3d6b3e7d3a4924b5ec.
