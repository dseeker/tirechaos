# Garage Studio lighting bracket (source-only review proposal)

This is **not a rendered visual approval**, photorealism claim, new PBR scan, or production setting change. The previous actual published 45 native card readbacks show distinctive original liveries, but stock rubber looks flat/grey and narrow sidewall micro-detail is muted. Test existing real photographic lighting before changing any rubber assets or selecting a new HDRI.

## Three matched lighting arms

Existing licensed asset: [Poly Haven Studio Small 09](https://polyhaven.com/a/studio_small_09), Sergej Majboroda, CC0; exact existing 1k HDR and original source credit in source_art/NOTICE.md. Reflections, sky radiance, color, camera exposure, background and pedestal remain identical. Current accepted f/8, shutter100, ISO280, native Forward+ physical light units. Contact spot 35,000 lumen at (-2,7.5,3.8), shadowing and marker remain fixed. Directional geometry, rotations, colors and shadow biases unchanged.

| Arm | Sky diffuse ambient | front-left key lux | rear-right rim lux | front-right fill lux |
| --- | ---: | ---: | ---: | ---: |
| A published | .82 | 3500 | 2200 | 1400 |
| B ambient-only | .54 | 3500 | 2200 | 1400 |
| C key/rim | .54 | 4300 | 2600 | 200 |

B isolates reduced diffuse fill with same lights; C redistributes existing directional fixtures while retaining the same nominal 7100-lux sum (not a calibrated total irradiance). Same photographed HDRI reflections and exposure in all arms. C may clarify shoulder/tread highlights and black rubber, or may underexpose; actual pixels decide. The physical contact spot is intentionally unchanged so floor/shadow testing stays controlled. No post-render grade.

Source native flags: B `--garage-studio-lighting-review`; C `--garage-studio-rim-light-review` (takes precedence if both positive); explicit `--no-garage-studio-lighting-review` wins both. Default is A. Unsupported non-physical, Web/Compatibility, disabled source studio, or existing older exposure override remains A; no startup or player setting is enabled. No new texture/HDR or card asset, tire material, camera, scale, fitting geometry, gameplay or saved profile change.

## Native screenshot gate proposed; not dispatched

Use an immutable candidate tree and exact Godot 4.8 native Forward+ Vulkan physical-light configuration. Verify checkout SHA before capturing. For fitted frames first compose the independently held exact fitting support correction (default fitted scale and real contact preserved) and verify that composition locally. The source-only light experiment merges cleanly with it; do not activate any unrelated held change. Document native device/renderer and all args. The capture harness refuses headless, non-Forward+, or missing 40-character exact source SHA. No fake screenshot fallback.

Each arm uses the actual isolated Garage Studio view (960×540), fixed human eye 1.65m, 46° lens, camera distance 7.25m, fixed yaw27°, neutral stock mesh or actual Custom design plus fitting slot 1, same one-metre marker.

- Child bicycle: stock and Red Comet + Moorland Cleats.
- Luxury car: stock and Atelier Titanium + Glacier Studs.
- Ultra mining truck: stock and Titan Fleet + Alpine Chains.

For every subject/variant, save the original direct viewport PNG and an actual background-only diagnostic using the same camera and light (temporarily hide only the real tire and fitting child). Twelve raw PNGs per arm, 36 total. These separate empty backdrop frames are diagnostic measurements, not marketing shots. Preserve alpha and no filtering. Each manifest reports exact source SHA, engine, renderer/display, physical settings, existing HDR SHA256, per-subject actual tire mesh hash, physical bounds and scale, fitted primitive counts/hash/poses when available, shader source hash and all material uniforms, camera eye/target/viewport and each raw file hash. Verify identical geometry/material/camera/settings across A/B/C except the two intentionally changed lighting values/groups.

Example only, after reviewer approves immutable native workflow YAML and actual GPU/desktop display:

```sh
# Checkout reviewed immutable source; verify git rev-parse HEAD equals SHA.
# Run in three clean isolated output directories; no auto release or Pages deploy.
godot --rendering-method forward_plus --rendering-driver vulkan --path godot \
  --fixed-fps 60 --script tests/garage_studio_lighting_bracket_qa.gd -- \
  --source-sha=<exact-40-character-reviewed-commit> --capture-dir=/output/A
# B adds --garage-studio-lighting-review, C adds --garage-studio-rim-light-review;
# each gets its own capture directory.
```

Actual reference: [the original licensed Old Tyre scan listing](https://polyhaven.com/a/old_tyre), author MP, CC0, original 0.6m worn road-tire 4K PBR. Compare its published actual orthographic/preview rubber microtexture and edge highlights to the road tire's matched images; it is a surface reference, not an exact luxury car model or a mining/child class scan. Link the provider reference; do not manufacture a comparison by reusing or recoloring our screenshots. Also include actual background-only native frame and unchanged published native stock cards as clearly labeled scale-normalized historical reference. If source asset reference must itself be rendered under identical light, acquire the verified official CC0 GLTF and textures in a separate authorized review, no new source in this branch.

Review raw matched A/B/C grids with fixed-eye scale intact. The small bike will look small at true scale; if surface microtexture needs closer inspection, separately review the existing explicitly-invoked held Detail View at identical requested camera distance for all arms, labeled NOT SCALE COMPARABLE. Do not silently normalize/zoom any of the true-scale comparison. For stock inspect per-subject shadow/marker and rubber highlight contrast (P10/median/P90 measured using the actual matching empty backdrop). Reject clipped blacks/highlights, visible washed decals, weak rubber edges, altered framing or new shadow artefacts; choose current A if B/C are worse. Only after actual native GPU comparison and a separate Web unchanged/default check, decide whether to promote and rebake actual card images. No workflow activation, release, version, or hosted render in this source-only proposal.

The proposed immutable workflow draft is docs/QA-STUDIO-LIGHTING-BRACKET-WORKFLOW-REVIEW.yml (inactive outside .github/workflows). It explicitly selects and records Mesa software CPU Vulkan/Lavapipe, requires the real device identity and native Forward+ display, verifies all 36 raw PNG hashes/dimensions/manifests and exact subject geometry/material/camera before manual visual review. The strict verifier is tests/verify_studio_lighting_bracket_native.py. These would be **software-native** screenshots, not a physical GPU performance/visual approval on the user's Windows or Apple Silicon equipment. If the eventual user-device comparison is requested, repeat the same manifest capture without software forcing, report actual GPU and never mix results in an unlabeled board. Do not copy the draft into an active workflow or dispatch until approved.

Local source-only QA: direct source 104 (four arms ×26), all15 true-scale existing QA 440 (four arms ×110, every complete log byte-identical), existing actual 45 card provenance 229, showroom25 and fitting physics28, total826 direct. Independently local-only support composition 104 additional source assertions. All six representative stock/fitted geometry SHA and 34 actual material uniforms exact between all four arms in each suite; corrected preview support poses are independently hashed and unchanged on the composed arm. Zero screenshots rendered.
