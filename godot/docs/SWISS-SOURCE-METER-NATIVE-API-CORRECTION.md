# Held Swiss native source-meter fixture correction

Original exact actual run 52570262551 attempt1 failed all seven arms before
capturing a frame. Original raw official artifact 18168209014, SHA-256
b9be2552af84cd8b7c136584ef7d3d6f92746990166c22ba5d4a67fd2ce0b85f
(63,844 bytes, 93 CRC-clean entries), retained independently. The source and
staged trees remained exact. Actual shader material getter at line19 was null;
converting null via float() failed, then the fixture returned no environment
witness and all seven arm processes timed out. No native frame or light effect
claim. Keep prior RED.

The actual source outdoor_sky shader SHA-256
0a8d482fdbe31b2f47c529e4b0489221a3cf2d2075846223231932736ceb0586
declares diffuse_ceiling as a float default2.8. The Godot API distinguishes
material overrides from defaults:
https://docs.godotengine.org/en/stable/classes/class_shadermaterial.html
https://docs.godotengine.org/en/latest/classes/class_renderingserver.html .
Actual tiny local Godot4.8 dummy-headless introspection returned null for
both API values despite listing the float uniform; no native default claim.

Correction is QA only: actual material override if present, otherwise real
native RenderingServer.shader_get_parameter_default on exact shader RID.
Require typed actual shader default ~=2.8 and typed effective value; no
numerical fallback. Additional comparator verifies actual default/read source,
unchanged across arms. No authored source, source lighting, mesh, game,
registry, material, camera or meter arm change.

Before any full native scene, run a tiny actual native Forward+ shader-only
preflight. It uses exact shader and scratch tiny panorama, not production
scene; actual typed default and explicit scratch material override precedence
must pass, actual checked CPU device, report raw even red. Fail closed if
actual native API cannot expose it; no game scene runs in that case.
Full seven arms retain every original comparison and scene/art gate.
