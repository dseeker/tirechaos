# Combined garage detail + all-15 tire art actual QA plan (held)

This QA-only child is based on clean runtime composition `6d8d44e7dc2a1b4ee2473d2a5203266137fb9c65` (exact reversible all15 art f9f0876dc0d188beff15ffdc556e563e3ca6759a plus the isolated detail-camera source). The clean runtime parent preserves the giant nominal fitting clamp byte-for-byte, the later metadata-only fitting hunk, and all default/negative logic. Do not copy QA helpers to main or a shipping release. Do not start a hosted workflow until the parallel source/visual gates and runner capacity permit. Preserve the existing giant `tire_fittings.gd::_section_radius` nominal clamp and separate metadata-only `_instances` hunk.

## Scope

- Same exact composed tire assets and material flags for both negative/active camera arms. Existing tire-art independent source/bound-texture/real rolling QA remains required; this is a shared garage/inspection camera gate, not a replacement or another full physics matrix.
- Actual public garage on a fresh isolated QA profile. Inspect earned and locked card controls using real keyboard or pointer/scroll; never enable developer mode, inject unlocks, apply cosmetics/fittings, equip another tire, alter scores or write career progression.
- Native: all 15 actual stock models with TRUE SCALE default, DETAIL FIT and restoration. All 30 actual compatible fitting previews, verify CPU metadata and complete projected geometry. Actual unscaled model transform, mesh geometry hash/resource, material resource and fitting resource identity unchanged within each camera toggle. Explicit negative wins. Record same physical gameplay state and career save bytes. Actual reduced-motion public checkbox, camera-only user turns and real window resize. Capture all 15 actual detail showroom/framebuffer and representative 5 fixed-eye comparisons, fittings and resize. No simulated collisions.
- Export Web once, same PCK SHA with QA-only HTML launch flag arms, exact same approved tire-art flags in both. Actual browser pointer/scroll garage all 15 stock detail and representative five actual attachment previews covering the four fitting families; manual camera-only turns and livery previews, exact same selected resource identity and projected vertex bounds, resize, negative and unchanged actual career save/gameplay. Existing Web UPDATE_ONCE redraw through user controls, screenshot after actual engine frames.
- Native real all 30 compatible fitting resources; browser representative actual five (both small and giant). Compare actual rendered screenshots to decide quality; no photorealistic claim from geometry tests alone.

## QA-only source

- `godot/scripts/garage_detail_qa_observer.gd`: read-only actual mesh hash, selected material/resource identity, model transform, projected vertex and CPU attachment metadata corners against actual SubViewport. No visual or game mutations.
- `godot/tests/garage_detail_actual_qa.gd`: actual native game garage/test script.
- `godot/scripts/garage_detail_web_observer.gd`: read-only actual public control rectangles clipped to real viewport/scroll, selected class and camera/geometry snapshots, cache only when actual visual/camera/viewport signature changes.
- `godot/tools/qa_garage_detail_browser.py`: real Playwright public UI, exact same PCK two arms, accepts explicit ordered approved `--art-flag` values and `--include-ultrawide` only if that feature is composed. This exact f9f composition requires all nine approved art flags. The QA observer reads the actual attached material's existing tread/observed/photo row paths and validates the exact selected source for all 15 classes; camera-mode identity includes that witness. No synthetic reference material or extra shader/resource mutation.

## QA-only WebStatus hook in this test child

The following disjoint hook is already added to this composed **test-only** `godot/scripts/web_status.gd`. Existing QA, public bar and all ordinary-player telemetry behavior remain unchanged; independent tire lane QA hooks can be composed later without replacement:

```gdscript
# At class scope:
const GarageDetailQA=preload("res://scripts/garage_detail_web_observer.gd")
var garage_detail_qa:=GarageDetailQA.new()
var garage_detail_qa_enabled:=false

# In the existing _ready(), immediately after explicit ?qa=1:
garage_detail_qa_enabled=qa and bool(JavaScriptBridge.eval("new URLSearchParams(location.search).get('garage-detail-qa') === '1'"))

# In existing _process read-only QA section, after obtaining scene and graphics_settings:
if garage_detail_qa_enabled:status["qa_garage_detail"]=garage_detail_qa.sample(scene,graphics_settings)
```

All prior source/atlas/physics telemetry remains untouched. No new ordinary player tracking or JavaScript gameplay writes.

## Run after exact source composition

Use installed pinned Godot 4.8 and official actual native/Web CI environment. Native import + parser check then one active and one explicit-negative run (isolated XDG user data), real UI render. Use these exact nine art flags in both arms: `--tire-bike-source-v1 --tire-industrial-source-v1 --tire-loader-suv-source-v1 --tire-farm-source-v1 --tire-class-source-v3 --tire-motorcycle-source-v1 --tire-mini-car-source-v1 --tire-performance-car-source-v1 --tire-heavy-truck-source-v1`.

`godot --path godot --rendering-method forward_plus --rendering-driver vulkan --resolution 1680x720 --fixed-fps 120 --script res://tests/garage_detail_actual_qa.gd -- --v04-world-preview --garage-detail-review --expect-garage-detail [the nine approved art flags above] [--ultrawide-review only if separately composed] --capture-dir=<actual frames dir>`

Negative arm: substitute `--no-garage-detail-review` for `--expect-garage-detail`, preserving same positive and art flags so negative precedence is observable. Full native and actual Web results require clean engine process exit and no script/shader errors; retain red raw evidence.

Browser separately export with the repository's existing `build_web.py --world-preview` once; run `python3 godot/tools/qa_garage_detail_browser.py --dist <exact PCK folder> --out <raw evidence> --art-flag=--tire-bike-source-v1 --art-flag=--tire-industrial-source-v1 --art-flag=--tire-loader-suv-source-v1 --art-flag=--tire-farm-source-v1 --art-flag=--tire-class-source-v3 --art-flag=--tire-motorcycle-source-v1 --art-flag=--tire-mini-car-source-v1 --art-flag=--tire-performance-car-source-v1 --art-flag=--tire-heavy-truck-source-v1 [--include-ultrawide only if separately composed]`. Use actual installed Chromium with software renderer as available; no hardware GPU/AAA claim. Verify raw artifact hashes and visibly inspect paired actual screenshot boards before promotion.

Local source-only supplement: actual Godot 4.8 isolated test (simple meshes, not game assets) verified the observer mesh-hash/projection and browser-helper syntax; browser Python syntax checked. Native full actual test and exported browser traversal have intentionally not been dispatched. Python syntax checked after exact flags and attached material witness added. Local isolated Godot 4.8 actual material factory and actual catalog application (all 15 × three designs), actual all 30 fitting meshes/counts and opt-in CPU metadata verified 165/165 with the composed fitting source; this is source/material/fitting construction only, not actual game renderer. The first local partial-project attempt could not load unrelated CampaignPowerups dependencies, so the isolated probe used the exact material factory plus exact catalog action rather than full CareerRuntime. Actual game parser/visual retake still needed; don't report acceptance until measured.
