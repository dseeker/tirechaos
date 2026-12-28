# Showcase screenshot provenance

[Return to game showcase](../../README.md)

These are actual game viewport captures from **v0.2.0-preview development candidate** [`a152a466`](https://github.com/dseeker/tirechaos/commit/a152a466b00123155f6a3e2f58c2de1a2ccf5c06), source tree `9d6c0f9b9fce3aaf5fd2a9bc56bfcd9c35e1f7a2`, on December 25, 2026. Godot 4.8, 1600 × 900 native Compatibility/OpenGL 4.5, Mesa 25.0.7 llvmpipe CPU renderer. A separate temporary project copy used the Web profile's existing physical-light-units=false and TAA=false settings (rather than forcing Compatibility onto desktop photometric lighting). This is a local visual-preview configuration, **not an exported WebGL build or Forward+ GPU benchmark**. Actual browser and GPU acceptance remain separate.

The automated capture fixture `ux_review_capture.gd` opens the real scenes, uses regular input/launch entry points and waits for physical state changes. No authored geometry, lighting texture, camera pose, HUD, tire transform, collision or score was fabricated for the captures. The recorder disabled the render loop between captures; no real-time performance claim follows. Images are lossless WebP encodings of the original viewport PNGs with all decoded RGB pixels compared exactly, not painted, cropped, composites or generated concept art. Raw files and compressed checksums below identify the source captures.

| Image | Original capture | Scene/action |
| --- | --- | --- |
| [irish-meadows-launch.webp](irish-meadows-launch.webp) | `CR-01-ready.png` | Fresh career, ready at default 12 m/s, no history seeded. |
| [irish-meadows-impact.webp](irish-meadows-impact.webp) | `CR-07-real-impact.png` | Actual default Space launch, real starter tray hit; HUD 315 points. |
| [career-garage.webp](career-garage.webp) | `CR-02-garage-top.png` | Opened with G on a fresh profile; one of fifteen tire classes earned. |
| [avalanche-100-release.webp](avalanche-100-release.webp) | `AV-03-release.png` | Existing example field; selected valid 100-tire dump pattern and started normal countdown/release; completed 30 hits and 4,242 points. |
| [mode-menu.webp](mode-menu.webp) | `NAV-04-menu-from-avalanche.png` | F8 after actual Avalanche result/replay, eleven selectable modes. |

## Integrity

| Image | Original PNG SHA-256 | Lossless WebP SHA-256 |
| --- | --- | --- |
| `irish-meadows-launch` | `e784e32b89a57e188e40e70d997042850e1eace256f15c5d0d1956f4d823c0f8` | `3ce930969a56909fd0c08fbfd69ea2f2e4978f0b6d7c8c97ff1bd407594dce63` |
| `irish-meadows-impact` | `775a101c320089dd769e61e8b1c099e15ec212c7b8fa1202ce0aed56c72d063b` | `93b5d377a5fe7e53d4d57552b14f84a67e31dc3fe55d643207fe6a8c2c3d9099` |
| `career-garage` | `71ecf7d171b3246a75055e9941166dd67f5a6e18951c2a33171fb61d9ac061e5` | `0ace00c2a1d0d7d4fffb75ee13e149395a1ef044bcf8a0e2002166ba020a65ca` |
| `avalanche-100-release` | `e6443bc1953f7558186100c7776e8b5025b85e9db357ffd991542782be07674a` | `80dc2ff737b077084f4cfee115f4420070834f6a933709015a8fd582039fcd52` |
| `mode-menu` | `18f73b5f0b2784e6d32112c6c71c366af76ebb2229326009fdc039f8c073db71` | `cbd85c2293fb7f12c317e39c7fa91631a84e8b1d4528cbc94cc3dd29c93f5fbb` |

## Validation of the player documentation

With fresh isolated userdata and the exact candidate source, the normal `godot --headless --path godot --quit-after 12 -- --low-quality` entry point started and exited without script errors. The `tests/career_default_launch_qa.gd` fixture passed **6/6 assertions**: new child bicycle tire, actual default 12 m/s, Space launch, physical B0-LIGHT-01 produce-tray hit, 315 score, mesh removal and collider disabled. The screenshot route continued naturally to 605 points / three hits, with four shots left, then returned to READY and recorded a replay. See the [earlier integrated route evidence](../../godot/benchmarks/descent/legacy-route-merged/README.md).

Use `python3 docs/check_showcase.py` to check local document and screenshot paths and Markdown heading anchors. External play/download links point to the official project Pages and GitHub Releases; a candidate's version may not yet be published.

## Upcoming v0.3 feature previews

Actual engine viewport captures from individually tested development branches, not a fully integrated or deployed build. Native Compatibility/CPU rendering; the WebP files are resized to at most 1280 pixels wide and compressed for the showcase. These shots are not hardware GPU or real-time performance evidence.

| Capture | Feature source | Evidence | Original PNG SHA-256 |
| --- | --- | --- | --- |
| [garage-v03.webp](garage-v03.webp) | `de316a983109` | Fresh career garage; earned collection and lock states. | `9f63c996346d6ea23411bdecfd631c71f20b313d82f14b56f96e61b463744746` |
| [mode-hub-v03.webp](mode-hub-v03.webp) | `63c1047d3da8` | Premium main mode hub with actual geographic hero. | `2d73b22396d141bb5d30aa04b82666d1ec71f58032bc87d6dbbe986ae3c73a97` |
| [snow-contact-v03.webp](snow-contact-v03.webp) | `095b859f3a03` | Actual natural Swiss slope at 54 km/h; powder and visible tread. | `76c93ba55ea30634971b63b454242b021f82c4ffaf875a5450013e4ca0bc6fd8` |
| [caldera-v03.webp](caldera-v03.webp) | `865057cc6d4b` | Staged physical lava contact; heat drives dark smoke and surface damage. | `7709bd9a107fe50ad3bfa961a9012105e5f2a3da926c04cf4f832a2c567b45fa` |


## Published v0.4.3 browser preview

Actual exported Chromium viewport captures from the published v0.4.3-preview exact source `6ec0c924093cedbd232500f708386eab801c0448`. [Production workflow run 52174644895](https://github.com/dseeker/tirechaos/actions/runs/52174644895) passed all nine jobs. Original `godot-browser-evidence-attempt-1` artifact ID 18005108299, archive SHA-256 `25ecb47628d9b526d72a3c79e2c76af16b9580c17c4b6b970c76402f0ae85850`. Captured real WebGL2 Compatibility viewport at 960×540; no scene or UI modification, no crop, no retouch and all decoded RGB pixels of lossless WebP files exactly match the original PNGs. This is running exported game evidence, not native Forward+ or physical GPU performance evidence.

| Image | Original capture and actual action | Original PNG SHA-256 | Lossless WebP SHA-256 |
| --- | --- | --- | --- |
| [browser-v043-mode-hub.webp](browser-v043-mode-hub.webp) | `02b-mode-hub.png` actual mode hub | `042626b16a88703bb768bdace5803f6733fe31a6cf6a434405c6ff92bb340199` | `72ed35d2c8fcab5a439e864ddcdfbc0db588fbe26003f6ff30ef445ceca7391c` |
| [browser-v043-garage.webp](browser-v043-garage.webp) | `02c-garage.png` actual garage, starter tire and locked classes | `b276d9e7ad0e15d673feb01ea5abe24918e3997654079b0c422ed773eb56c97a` | `320bea965051a255d538602392f85aa9a29a5744faf0366bd00b8ad6092f6e1c` |
| [browser-v043-impact.webp](browser-v043-impact.webp) | `04-impact.png` actual produce carton impact, 314-point HUD | `a6c872d8eb3833025ea21358e56f3a44b21b8779e19a5be0bb65a0280046f5eb` | `c36d591673913d51189349c028db3b518565a7bbe11c7ca23a495c3a31f09292` |
| [browser-v043-auto-ready.webp](browser-v043-auto-ready.webp) | `06-auto-ready.png` actual same-world automatic READY, 883 points and four shots retained | `a0cff36d81325ca2c4c559273ea4a40b147914289916a0886c6a760e2cf47a08` | `c939365c93b7c2b982a25e5ae43d355ec765cf427079d765f2f50c797b98f26f` |

The official browser evidence records actual legal launch, score/collision, physically supported zero-linear/rim-motion end, and same-world automatic readiness. The complete route was 955.151062 m, 883 points. The held v0.4.4 and later art candidates are deliberately absent. Current visuals are work in progress, not a finished trailer.
