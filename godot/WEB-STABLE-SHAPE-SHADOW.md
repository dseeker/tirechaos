# Optional Web projected shadow: rotation-stable primitive support

## Scope and actual defect

The established Web/Compatibility projector already replaces noisy directional shadow-map sampling with bounded, world-ground-conforming meshes; `--web-shadowmaps` is the established legacy shadow-map alternative. The current optional feature does **not** choose, disable, or replace that backend. It only corrects a geometric defect in the existing projected caster extent calculation. It is off by default; `--web-stable-shape-bounds` opts in on actual Web/Compatibility (or explicit headless QA). `--no-web-stable-shape-bounds` wins, and the existing explicit shadow-map alternative remains authoritative. No physical body, mass, collision, shape, camera, score, or light policy is modified.

The game uses `CylinderShape3D` for the real tire collision envelope. Legacy `_body_aabb` transforms eight corners of a local box around each shape. Pure roll about the axis of a true circular cylinder makes that *box* swell by √2 at 45°, even though the actual circle is unchanged. The old projected shadow incorrectly pulses in width, area, and brightness. An actual Godot flat receiver fixture measured x/y extent and projected mesh width ratio `1.4142135` and geometric footprint area ratio `1.6094758` through roll. The opt-in ratios are exactly `1.0`. This is a separate residual issue from flickering shadow-map texels or vegetation LOD.

The corrected visual estimate uses the analytic support extent of the oriented cylinder `r*sqrt(bx²+bz²)+(h/2)*abs(by)` per world axis; spheres use the corresponding transformed radius support and capsules add the world-axis support of the axial line segment. Other shapes retain previous bounds. Source geometry references: [Godot CylinderShape3D](https://docs.godotengine.org/en/4.8/classes/class_cylindershape3d.html) and the maintained [Jolt cylinder support implementation](https://raw.githubusercontent.com/jrouwe/JoltPhysics/master/Jolt/Physics/Collision/Shape/CylinderShape.cpp). No external plugin, copied code, or asset is bundled. Godot's [3D shadow mapping documentation](https://docs.godotengine.org/en/4.8/tutorials/3d/lights_and_shadows.html) explains shadow-map quality/bias/distance tradeoffs; [Compatibility renderer limitations](https://docs.godotengine.org/en/4.8/tutorials/rendering/renderers.html) and the project settings confirm Forward+ screen-space contact shadows/other advanced paths are not a portable Web solution. We retain the existing proven Web path instead of adding an unsupported/hidden shadow replacement.

## Evidence (two independently executed actual WebGL diagnostic runs)

Actual Web engine JS/WASM from the deployed public game, `https://dseeker.github.io/tirechaos/index.js` SHA256 `c430d0e8fbfdbb756b1809ef7b5bb5a3131325ed100bd23c8ff9f353129bbd16`, `https://dseeker.github.io/tirechaos/index.wasm` SHA256 `ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0`, reporting official Godot 4.8 stable. Actual Chrome for Testing 159.0.8154.112 headless SwiftShader. Each local run used one tiny diagnostic PCK across default/active/negative flags. First actual PCK SHA256 `cf1d02779b4c1301ac7f760053d907bb4a4cce4c992d440d5aa564b5da1d8434`; independent fresh repro PCK `6bd834d9c36fb8c3e1be7eff59897e2976878f327fae8d006f9e781b69d9c55a`. The diagnostic renders real game projector code and a cyan symmetric circular collision/visual cylinder over a real receiver, not a marketing screenshot or full game pixel test.

| Actual raw WebGL pixels | Original | Optional support | Explicit negative |
|---|---:|---:|---:|
| Visible shadow area at fixed camera/world pose, spin 0° | 1,383 | 1,383 | 1,383 |
| Spin 45° | 3,011 | 1,383 | 3,011 |
| Spin 90° | 1,383 | 1,383 | 1,383 |
| Max changed pixels among seven fixed-pose captures | 4,054 | 0 | 4,054 |
| Same translated camera, spin 0° versus 45° | 3,961 | 0 | 3,961 |
| Return to initial camera and spin | 0 | 0 | 0 |

Both actual runs matched exactly. All ten explicit-negative raw PNGs are byte-identical to original. Optional spin0° is byte-identical to original, preserving actual visible shadow rather than hiding or weakening it. Integrated neutral darkness original 38,503.8→95,337.2 while optional stays 38,503.8. Real actual ground mesh width legacy .868→1.228m, opt-in .868m. The fixed-angle diagnostic is limited to this measured residual pulse, not a guarantee of no flicker on all terrain, vegetation, browsers or real hardware.

Actual headless QA: all three flag arms 7/7 shape support and real ground projector; deterministic sampled surfaces of actual tilted cylinder/sphere/capsule are contained. Actual next-generation legal Space gameplay with existing headless-installed projector all three arms 4/4: 1,020 visible hero shadow frames each, distance20.497323m, score540, two actual hits, identical physical/camera/score witness `4e81254cd4ff2caac6428844bc3a5e6195b23bd0c7c32c700c677eed6df6993e`. Default/negative actual shadow witness exact `4522fee8aa04612bd27d66ebf8bf8ceac1b7533f88bc436a8a3458c9af7ee00e`; active changes visual shadow geometry only. Full released browser game and player device performance remain future real integration validation; optional remains off.

## Reproduction

`godot --headless --path godot --fixed-fps 120 --script tests/web_stable_shape_bounds_qa.gd -- --web-stable-shadows [--web-stable-shape-bounds] [--no-web-stable-shape-bounds]`

`godot --headless --path godot --fixed-fps 120 --script tests/web_stable_shape_gameplay_qa.gd -- --capture-mode --web-stable-shadows [--web-stable-shape-bounds] [--no-web-stable-shape-bounds]`

The independent actual WebGL tool `python godot/tools/test_web_stable_shape_bounds.py --godot <Godot4.8> --browser <Chromium/Chrome-headless-shell> --engine-dir <exact-released-engine-JS-WASM> --out <new-local-directory>` builds a tiny PCK with the exact repository projector, verifies the official engine hashes, retains each actual screenshot and raw telemetry, and fails if the old defect cannot be reproduced, opt-in visible shadows differ at identical poses, or explicit-negative output changes. No full game asset pack, Web template archive, or hosted runner is needed. Requirements: Python playwright, NumPy, Pillow and an actual browser supporting WebGL2. Use official same-version loader/WASM only; the tiny fixture does not include unrelated game assets. Hardware GPU, terrain-depth and vegetation/culling transition checks remain separate.
