# Native iPad updated Settings + map touch composition (held, source only)

Direct parent `751483123d482e3b4abc1c0b33c654ae312c18fa`, the previously
held native full-3D + touch source composition. Independent combined
touch/quality source `360c66d9d7b9d2ff9a774dbef7dfc6c8d4887914` has actual
reported native headless 298/298 checks, including original Settings category/
slider intents, map pinch/cancel and saved touch preference provenance.
Those are **not** tests of this narrower native-only reconstruction,
actual iPad device evidence, or publication approval.

## Scope of exact reconstruction

Keep the held native iPad profile. The iPad preset (both explicit custom
features, actual native resource filters and all original Web/desktop preset
bytes), original project.godot, Metal Forward+ isolated stage override,
original full assets, original renderer quality, Jolt 120 Hz, actual mode
gameplay, score, physics, user preference serialization and CI template
remain unchanged. No safe-area adoption, speculative UI replacement,
Web full-quality sidecar, public workflow or device/signing change.

Three updated runtime files copied **byte-for-byte** from exact 360c:
* `godot/scripts/free_explore_map.gd` blob `b33aa82845483e7ea07fb01c6ebebc73f0ee5806`.
* `godot/scripts/free_explore_panel.gd` blob `e0a869d344d806a9d9355b4e39f0154badcf2d14`.
* `godot/scripts/touch_first_profile.gd` blob `76bb0ed47c401ba67867a70d2cbf024b0e0194b6`.
Two mixed source files narrowly reconstructed:
* `godot/scripts/touch_first_controls.gd` from exact combined blob
  `ceda2186e27dd5c5a7bba39f0e9928b6b3955c9a` -> native-specific
  `077b54ee55cca357130e80859e255918908a587d`. Seven unique exact Web-only blocks removed
  (47 lines: preload, bridge/counters, ready install, exit dispose,
  boundary clear, Web-only event release correlation and Web snapshot).
  Native real ScreenTouch.canceled handling, map pair/suppress-other-finger
  logic, actual native slider intent, settings actions, modal and scene
  lifetime behavior otherwise identical to combined source. There is no
  sidecar file, preload or callsite to compile or ship. Preserve genuine
  native cancellation before coordinate conversion; no artificial events.
* `godot/scripts/player_settings.gd` from exact combined blob
  `c815ab83e45776f6607b0ea0e4dab6869f05fe63` -> native-specific
  `99151104ba39e357f14782944f1ff793c9daecb7`. Five unique exact Web full-quality-only lines
  reversed: dedicated scale constant, function signature/scale expression,
  call and label override. Compatibility quality function block is
  byte-identical to previous native held 75148; native and ordinary Web
  scale selection/labels unchanged. All responsive Settings categories,
  focus, scroll body, toggles, authoritative callbacks and saved-OFF
  provenance otherwise identical to combined source.

Actual Settings/map fixture sources copied byte-for-byte, parent core/
preference fixtures kept:
* `godot/tests/touch_settings_layout_qa.gd` blob `fcd07e8a5b5251173da19fa86ea05e8fa6ed0424`.
* `godot/tests/touch_map_gesture_qa.gd` blob `90416f997b61e760d1fa65d20df6a476716afd4a`.
No hybrid fixture claims native source executed via old combined tests. Source
reconstruction uses unique literal matches, not fuzzy patch or inferred
runtime behavior. Existing separate Web testing retains its own full-quality
profile and cancel bridge; this is not that branch.

## Source pin/scope guard

All current 18 runtime file blobs pinned:
* `godot/scripts/advanced_trials.gd`: `575a7cfb5792f2d81156480914a14f92f55502b5`
* `godot/scripts/avalanche.gd`: `2295391e9471742ecd2b1aa3c17688c15ee5abdb`
* `godot/scripts/chaos_creator.gd`: `5ce71a5f368f1dc6ea6815f1560a4a589e0b1333`
* `godot/scripts/descent.gd`: `865a9d2514018e5a6399e799e7132ee97bc917c6`
* `godot/scripts/everest/everest_nextgen_stage.gd`: `bca7a16cf8fa079802505b60c64d59dd58f96ad5`
* `godot/scripts/experimental_features.gd`: `76cc3f982d410012689d2fa9b88027a24a4ff649`
* `godot/scripts/golf_timing_hud.gd`: `be27963f9b2374c57303d6ec204a03424088c450`
* `godot/scripts/mode_hub.gd`: `428ee8e25d34e291a45ded5dc4a39f146bf34f36`
* `godot/scripts/mode_navigation.gd`: `cc9825fad6a6e1dda4587710a6dcae99a62c7a6e`
* `godot/scripts/swiss/swiss_nextgen_stage.gd`: `eb8fbb25bb8487cd57e8a86b6092e04404dded84`
* `godot/scripts/tire_lab.gd`: `6a20e3275fc7977aee35dbb703d4cc453d8a2ce6`
* `godot/scripts/tire_trials.gd`: `95de3830a453cc8bbe3ddc8b59837489fa054010`
* `godot/scripts/touch_first_controls.gd`: `077b54ee55cca357130e80859e255918908a587d`
* `godot/scripts/touch_first_profile.gd`: `76bb0ed47c401ba67867a70d2cbf024b0e0194b6`
* `godot/scripts/player_settings.gd`: `99151104ba39e357f14782944f1ff793c9daecb7`
* `godot/scripts/touch_preference_provenance.gd`: `2b93da9cd560dda102c73b54be7cd06a0a1edb87`
* `godot/scripts/free_explore_map.gd`: `b33aa82845483e7ea07fb01c6ebebc73f0ee5806`
* `godot/scripts/free_explore_panel.gd`: `e0a869d344d806a9d9355b4e39f0154badcf2d14`
Eight original Web/native terrain/quality scope files also pinned:
* `godot/scripts/irish_meadow_art.gd`: `8b80366b91fb7498c2c485e01a37b87d6afe2d86`
* `godot/scripts/mountain_world.gd`: `6db035cc462b42630703e2e515ae81fa8862624d`
* `godot/scripts/regional_ground_ecology.gd`: `919aeb671f048a27efdc67fd8961d519a9f98eea`
* `godot/scripts/regional_upland_landscape.gd`: `a1410e3d7bfef9d24e124808a7a30af5d149a9f2`
* `godot/scripts/web_profile.gd`: `b9910829aafa0ce8214987e39acb0bfda73ffe07`
* `godot/scripts/web_status.gd`: `960f0bf7c5d8d530f510d62d0e4738f9f5ab9928`
* `godot/tools/build_web.py`: `20cefcf549dee2ccb92eb12132e252af0d6aa4b0`
* `godot/scripts/desktop_visual_quality.gd`: `b036e35da4a8729d4eeb0e7f6dbe70337b4d50ae`
The held original Descent, Swiss and Everest script blobs in the runtime
pins are deliberately unchanged from 75148 (360c differences there are
separate Web quality policy changes). No terrain, visual-quality, shader,
asset, project config, old export preset or Web packaging change. The
read-only stage gate also refuses the Web cancel bridge file appearing in
this native source and preserves original 16,422-byte old preset prefix
SHA256 28d424eaad35afa7cf7e7c3a22ca25db74139506b61d74c358e9f0e00957f54c.
Future actual native export must name compiled Settings/map/touch scripts
and existing full native asset pack witnesses, and fail if the Web cancel
sidecar appears. No App Store or distribution IPA from this gate.

## Remaining tests and owner requirements

Independently reviewed exact reconstructed native source requires fresh
strict parser and actual combined native headless Settings categories,
slider intent, map pan/pinch/cancel, provenance restart, ordinary and
negative, core modal/world/launch/retry and all mode journeys, then actual
physical iPad with all rendered content at native Metal Forward+. Don't
claim physical 44-point target size, safe area, split/resizable layout,
orientation, touch keyboard or controller use based on logical headless
sizes. Those ownership/geometry gates remain separate. Existing explicit
saved OFF and profile inheritance stay authoritative.

The prior unsigned project-only build prerequisites remain: actual
nonsecret owner Team ID, actual owner bundle identifier, real numeric
monotonic build number; not fake. Xcode/SDK/macOS ARM64, pinned official
editor/template, actual native device plugin binary qualification,
unsigned structure only. Signed device/App Store IPA requires separate
real provisioning/signing and explicit approval. No owner secrets in
source or logs, no source changes or host activation from this document.
