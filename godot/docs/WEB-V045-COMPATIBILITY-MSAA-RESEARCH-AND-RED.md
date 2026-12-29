# Held browser raster edge AA review — actual requested 2×, effective 4, RED

Exact released main a03888ca39db3a1d408dfcca55c02ece1f3dced8. No release
or host. Independent from oriented shadow bounds, native1.0 sampling,
dust diagnostic, and resisted-impact Foley routes. No game geometry,
world/shadow renderer, capture scripts, physics, user quality defaults
or existing export settings changed. Real raster capture remains the
original capture; this is a source-only held preference and tiny test.

## What Godot 4.8 actually supports

The official renderer matrix says Web uses Compatibility; 3D MSAA and
supersampling supported, no alpha-to-coverage, TAA, FSR2, FXAA, SMAA,
PCSS or directional contact shadows. MSAA helps opaque geometry edges,
not alpha-scissor transparency or specular shimmer; 2–4× recommended
for ordinary geometry, 8× expensive. SSAA shades multiple pixels and
can help transparency/specular aliasing but scales cost by area and
is unsuitable as an unconditional Web default. Exact docs:
- https://docs.godotengine.org/en/4.8/tutorials/rendering/renderers.html
- https://docs.godotengine.org/en/4.8/tutorials/3d/3d_antialiasing.html
- https://docs.godotengine.org/en/4.8/tutorials/3d/resolution_scaling.html

Actual released `PlayerSettings` forces Web MSAA disabled at all three
tiers, even though project.godot declares msaa_3d.web=1. High3D scale .8
(64% of native pixels); prior independent native-scale1.0 proposal adds
56.25% shaded pixels and remains held. Do not combine experiments until
independent evidence. Current projected-ground shader is already smooth
analytic unshaded transparent radial coverage and does not use a shadow
map. `WebStableGroundShadows._physics_process` forces sun.shadow_enabled
false every tick. Consequently real shadow atlas resolution, PSSM split,
PCF filter or bias tuning does not affect this actual backend at all.
Existing `--web-shadowmaps` merely selects a different backend, not a
quality tweak to the current projected geometry; only evaluate separately
with actual map-specific captures. Godot recommends smaller maximum
shadow distance, bias calibration, split blending/appropriate map size
for real shadow maps; higher blur may improve temporal stability but
has artifacts and Compatibility's shadow pass can alter lighting.
Source: https://docs.godotengine.org/en/4.8/tutorials/3d/lights_and_shadows.html

Actual current Irish legacy grass color maps already have mipmaps and
preserved alpha coverage .42; current regional padded grass/turf maps
already have coverage threshold .34, heather/fern .42, aligned to
their shader thresholds; regional ecology shader uses anisotropic
mip filtering. Do not reimplement or market these as new. Legacy
Compatibility grass shader alpha-scissors .42 and uses linear mipmaps;
anisotropic filtering there could be a separate later source/material
experiment, not a demonstrated current regional fix.
Official recommendation: https://docs.godotengine.org/en/4.8/tutorials/assets_pipeline/importing_images.html .
No new asset or shader modification here.

## Independent reversible preference, held

One typed startup-latched WEB-only Experimental Features entry default
false. Absent and saved false remain off; explicit session positive
`--web-msaa2-review` or `?web-msaa2-review=1` requests browser High
only, negative CLI or `?no-web-msaa2-review=1` wins. No saved preference
writes from explicit query/CLI. Existing native 0/2×/4× and Web scale
.6/.7/.8 preserved. Low/Medium Web MSAA stay off. Positive High requests
2× only; allow engine/device fallback rather than force GPU allocation.
Native UI control unavailable; generic persisted settings and restart
latch unchanged. Cosmetic setting label explicitly says requested 2×,
browser may allocate higher/fallback. No claim exact cost.

Exact Godot GLES3 4.8 source independently inspected:
https://github.com/godotengine/godot/blob/6b1d9928daae3867beddb1110a99468b4b09cf34/drivers/gles3/storage/render_scene_buffers_gles3.cpp .
Engine config applies actual internal scaled viewport; disables MSAA
if device unsupported, caps requested samples against driver maximum,
allocates multisampled color/depth renderbuffers, checks FBO completeness
and can fall back. The configured viewport property alone does not prove
effective allocation. GL ES allows implementation sample count to round
up; source https://registry.khronos.org/OpenGL/specs/es/3.2/es_spec_3.2.pdf
(section renderbuffer image storage) and WebGL2
https://registry.khronos.org/webgl/specs/latest/2.0/ .
No direct framebuffer manipulation in production.

## Actual bounded tiny Web matrix, exact2 goal RED

Native actual helper/registry policy 10/10. One local tiny isolated actual
official Web engine matrix (no game export, no hosting, no heavy import).
Engine from independently verified actual official run52563333512:
wasm SHA ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0,
js SHA c430d0e8fbfdbb756b1809ef7b5bb5a3131325ed100bd23c8ff9f353129bbd16.
Actual Chrome headless151.0.7922.34, archive SHA3cfc2bd00d1bafcf8a68dc74c9c92bb7150ddc8d26ade948a776316e1cec4f14 CRC checked,
actual WebGL2 ANGLE Vulkan SwiftShader, exact Godot engine official
6b1d9928d console, no page errors. Real identical white diagonal triangle,
128×128 actual viewport readback, .8 scale; each arm fresh browser context,
actual saved false unchanged. Actual WebGL2 original engine calls observed
read-only via renderbufferStorageMultisample/getRenderbufferParameter
and FBO status (no state writes, no getError consumption).

- Stock requested0, no MSAA renderbuffers, actual PNG SHA0a4bff57f75855097e9f78a332fe2bf34824c6d4852596e74b53c2aa271b8dab.
- Positive requested2, actual two 102×102 renderbuffers (color/depth both
  requested2, actual RENDERBUFFER_SAMPLES=4), both attached to actual
  FRAMEBUFFER_COMPLETE, browser MAX_SAMPLES=4, actual PNG SHA1208bbe581cad7e7d7a02593c19913725b10ae172f7c2dffac682a2b64d65a08.
- Both URL flags negative: actual request0, no allocations, actual PNG
  exactly byte-identical to stock.
- Independently decoded actual positive changed685 pixels; stock/negative
  gray partial pixels442, positive707. This proves actual multisampling
  exercised known diagonal raster and negative control exact; does not
  establish real game foliage or shadow flicker/performance.
- **Exact requested 2× / allocated 2× strict tiny gate failed**. Driver
  legitimately rounded to effective4. No relaxation, rerun, forced
  framebuffer allocation or promise of 2× cost. Raw actual three PNGs,
  GL attachment/status/driver/provenance JSON, exact RED log, independent
  pixel summary retained. Only cosmetic registry label/group order changed
  after actual fixture; algorithm unchanged. Source-only no full game
  parser/release claim.

Before any host/full game qualification: choose explicit hardware browser
sample support/device identification, real original runtime allocation
witness where available (a property or MAX_SAMPLES alone insufficient),
actual game raw full-matched negative frames and physical/target/audio/
natural terminal, no changed geometry/capture procedure, no hardware
performance claim from SwiftShader. Actual unsupported device fallback
must be benign; any allocated sample-count cost question remains held
until actual frame time/memory on target device. The prior 52563333512
negative moving raster and zero-hit gameplay gates remain RED regardless
of this independent AA request.
