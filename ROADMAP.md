# Tire Chaos: release roadmap to v1.0

**Updated:** 29 December 2026 · Desktop-first Godot 4.8 · Product owner: Dan Seeker

**Public releases:** [Verified published versions](https://github.com/dseeker/tirechaos/releases) · [Play the Web edition](https://dseeker.github.io/tirechaos/)

The version numbers below are **feature milestones, not dates**. We increment the version when the promised scope and its measurable gates pass on the same integrated commit. A prototype on an independent branch does not count as shipped. The desktop edition is the visual reference; the lighter Web edition remains playable. No artificial timers end a moving career tire or storm; distance is a challenge/milestone, not the win condition.

**Continuous audit and implementation backlog:** [PRODUCT-QUALITY-BACKLOG.md](PRODUCT-QUALITY-BACKLOG.md) covers every actual game mode, screen, environment, task, evidence level and release acceptance gate.

**Photoreal replacement track (owner direction, 26 Dec 18:19 CET):** [Last Light asset-first replacement brief](godot/docs/LAST-LIGHT-ART-REPLACEMENT.md). The existing procedural look is not the visual foundation for v0.5. Build a clean replacement from authentic source assets and real terrain, starting with one Swiss slice; preserve tested game rules/colliders and the public fallback until the replacement passes review.

**Historical photoreal production track:** [Last Light-inspired geographic/scan workflow](godot/docs/PHOTOREAL-SCENERY-PIPELINE.md), including aligned SWISSIMAGE aerial color, real scanned scenery, calibrated lighting, living animation and matched native reference captures. Opt-in experiments remain off until actual visual and gameplay acceptance.

**Historical v0.4 release-gate checkpoint (26 December):** The first [255-suite native run](https://github.com/dseeker/tirechaos/actions/runs/51965603760) exposed 18 failures. The repaired exact-source [258-suite run](https://github.com/dseeker/tirechaos/actions/runs/51969356808) passed all 7,165 assertions, 99 independent trace validations and the actual exported WebGL natural run and automatic retry; Apple Silicon export passed. The desktop gate found a single genuine missed volcanic arch approach after the geography changes. A legal 271°/14 m/s launch now hits the unchanged arch, excavates 120 cells, throws seven real physical fragments and naturally settles; native and baked fallback agree in [focused verification](https://github.com/dseeker/tirechaos/actions/runs/51975177764). The [full 259-suite rerun](https://github.com/dseeker/tirechaos/actions/runs/51975720721) completed 258 suites successfully; the dense Dolomite natural career ran eight valid settled launches and timed out during the ninth after 360 wall-clock seconds. The only core correction gives the dense route the same 720-second CI budget as the existing ordinary geographic natural career, leaving gameplay and assertions unchanged. The [exact corrected full rerun](https://github.com/dseeker/tirechaos/actions/runs/51978387800) belongs to that historical release gate. No stage is promoted before the entire release gate passes. No timer-based completion or unearned points are used to make these gates green. See [visual release evidence](godot/docs/PHOTOREAL-ITERATION-2026-12-26.md) for all seven areas.

**Historical verified public baseline (28 December):** [v0.4.4-preview](https://github.com/dseeker/tirechaos/releases/tag/v0.4.4-preview), commit `15a0b5ebff14b8da39f59de5697b0ecbb8f35e71`, [production workflow](https://github.com/dseeker/tirechaos/actions/runs/52358912996). All nine exact production jobs succeeded (273 native suites, 7,688 assertions, 100 independent trace validations); actual exported browser gameplay, terminal/retry, desktop packaging and Pages publication passed. Independent actual public Windows/Linux/Apple Silicon download byte counts and SHA-256 digests matched their published checksums and verified build outputs. Native compile/package coverage is not a GPU quality or Mac launch claim. The wider source-scanned scenery and individual tire source replacements remain separate development work.

**Current verified public baseline (28 December):** [v0.4.5-preview](https://github.com/dseeker/tirechaos/releases/tag/v0.4.5-preview), exact commit `a03888ca39db3a1d408dfcca55c02ece1f3dced8`, [production workflow #72](https://github.com/dseeker/tirechaos/actions/runs/52388338399). All nine production jobs, 276 native suites, 7,782 assertions, 100 independent trace validations, actual WebGL natural career terminal/retry, all three desktop packages and independent public Pages/release asset byte verification passed. Desktop GPU/hardware and Mac launch remain separate user validation.

**All-tire art and marketing production (27 December):** [15-class stock/livery/fitting photoreal source audit](godot/docs/TIRE-CUSTOMIZATION-ROADMAP.md) and [mid-run cinematic gameplay capture / revised trailer](docs/MEDIA-PRODUCTION-ROADMAP.md). Treat these as separate explicit lanes, not incidental screenshots or a single shared scan; neither blocks an independently verified bug-fix release.

## Release train

| Version | Milestone | What must be ready | Status |
| --- | --- | --- | --- |
| v0.1 | Godot foundation | First playable native/web preview and base physics | Released, historical |
| v0.2 | Playable world tour | Six career regions, 15 tire classes, scoring gates, navigation, drone camera, geographic Everest, Web and desktop releases | Released, historical |
| v0.3 | Core playtest fix | Stable natural rest/retry, premium garage/hub, accessible early props, cinematic impacts, surface effects, Everest controls and five consumables, long Trials, release pipeline including Apple Silicon compile | **Public**; exact native/Web regression, Windows/Linux/arm64 packaging and release/deploy all passed |
| v0.3.1 | Current playtest hotfix | Remove oversized rolling clumps (retain fine dust and genuine impacts), Web stable contact shadows, session-only developer unlock; exact-source native/Web QA and packaged release | **Public**; exact native/Web regression, Windows/Linux/arm64 packaging, Pages and tagged release all passed |
| v0.4 | Big open mountains and believable scale | Extended tutorial, all six terrain expansions, 360° radial late-summit launches, distant destinations, 102 regional objects, ground relief and true tire size, long Avalanche | **Public**, historical release: [v0.4.0-preview](https://github.com/dseeker/tirechaos/releases/tag/v0.4.0-preview) |
| v0.4.1 | Player experience and stability | Distinct real Web quality settings, supported Avalanche natural rest, cross-platform UI legibility, genuine close impact framing and bounded surface/FX improvements | **Public**: [v0.4.1-preview](https://github.com/dseeker/tirechaos/releases/tag/v0.4.1-preview); exact production build passed 266 suites, 7,364 assertions, 100 trace checks, actual Web gameplay and all three desktop packages |
| v0.4.2 | Cinematic optics and camera consistency | Subtle distortion, chromatic fringe, projected/occluded source flare and lens contamination; coherent native and browser controls across modes, unchanged gameplay | **Public**: [v0.4.2-preview](https://github.com/dseeker/tirechaos/releases/tag/v0.4.2-preview); all nine exact production jobs, actual browser terminal/retry, three desktop packages and public asset verification passed |
| v0.4.3 | True-scale garage and safe camera operator | Default low Skate follow with physical obstruction safeguards; fixed human-eye READY/Chase and garage; coherent V7 rubber art and 45 real native cards; opt-in film grade, native selective focus/DOF and actual bounded motion vectors, reduced Web | **Public**, historical release: [v0.4.3-preview](https://github.com/dseeker/tirechaos/releases/tag/v0.4.3-preview) |
| v0.4.4 | Reversible player feature reviews | Persistent, individually reversible experimental settings; optional textured surface/contact fragments, stable regional vegetation, HUD refinement and source carton art remain opt-in | **Public**: [v0.4.4-preview](https://github.com/dseeker/tirechaos/releases/tag/v0.4.4-preview); all nine exact production gates and independent public package byte verification passed |
| v0.4.5 | Interaction correctness hotfix | Eliminate unintended unreleased charge launches during modal/focus interruption, clarify live versus pending Garage route context and remove near-collinear camera-axis warnings; three added native regression suites | **Public**: [v0.4.5-preview](https://github.com/dseeker/tirechaos/releases/tag/v0.4.5-preview), all nine exact production gates and independent public assets passed |
| v0.4.6 | Garage inspection & optional menu-controller lifecycle | Explicit Detail / True Scale, correct fitted visual support, optional menu-only A/B ownership and interruption/disconnect handling; saved settings and gameplay unchanged | **Candidate**: [v0.4.6-preview scope](docs/RELEASE-CANDIDATE-v0.4.6.md), full exact 308-suite, actual browser UI/play and all desktop packages before publication |
| v0.5 | Flagship visual quality | Photorealistic outdoor materials/lighting, shadow stability, living wildlife, coherent effects, art direction and actual GPU acceptance | Planned |
| v0.6 | Physical depth and complete career | All 15 classes validated, compliant tire prototype, true mass/impulses, all 10 powers on every applicable region, earned full career and mastery | Planned |
| v0.7 | Every mode and cinematic experience | All seven Trials, five Avalanche arenas, Creator, stable camera/replay/export and complete polished UX | Planned |
| v0.8 | Feature complete alpha | Integrated content balance, complete onboarding, controller/accessibility, saves, audio, all original-scope must-haves | Planned |
| v0.9 | Release candidate beta | Real device performance, usability/player testing, game balance, crash and regression closure, packaging and documentation | Planned |
| v1.0 | Production release | All release-candidate gates passed, owner accepts actual desktop experience, no critical known issues, public versioned artifacts and Web launch | Planned |

## Version acceptance checklists

### v0.3 — Core playtest fix
- [x] Exact native regression passes every suite and trace validator; actual exported WebGL game boots, accepts inputs, plays, scores, returns; no skipped failure-dependent steps.
- [x] Fixed natural-rest termination (including movement through valley and heat), 3-second automatic READY, no auto-launch, off-map failure, carry score/hits and volley.
- [x] Measured physical contact with varied buried rocks, lightweight cartons and wildlife; no invisible central walls; dramatic material-specific particles and cinematic camera with manual/comfort override.
- [x] Unified Everest launch and results controls, five earned consumables, actual multi-throw clearance; premium garage/hub and correct navigation throughout.
- [x] Seven extended Trials work through real objectives, restart and results; compile verified Windows/Linux/macOS Apple Silicon artifacts. Release notes and matching hashes. (Mac launch testing is not a requirement for this preview.)

### v0.4 — Open-world geography and visible scale
- [ ] **Photo-led Dolomite visual acceptance:** use real Schlern/Petz photographs as the benchmark; preserve cliff silhouettes, stratification, fractures, scree, natural forest belts and aerial depth across all map sectors. [Reference and acceptance criteria](godot/docs/DOLOMITE-PHOTO-ACCEPTANCE.md). Measured geography and passing collision checks do not establish photorealism.
- [ ] **Free exploration:** select a world and tire, inspect the playable terrain, choose and confirm a grounded pre-launch location, then aim/launch/retry normally. Keep career starts and progression fixed, no exploration rewards or score farming; validate safe placement, navigation and native/Web parity.
- [ ] **Every-region photo benchmark:** compare genuine wide landscape and near-ground reference photographs against actual in-game frames in every environment; audit detail coverage across the entire playable area, not selected screenshot sites. [Photo-driven art quality gates](docs/PHOTO-BENCHMARKS.md).
- [ ] Industrial optional tutorial, gentle broad Irish hill and larger Highland, Dolomite and Caldera, surveyed Swiss landscape and existing geographic Everest. Use real geographic data where available and clearly distinguish authored terrain.
- [ ] Dolomite onward: actual 360° launch choices from mountain summits, outward/downhill physical routes across all bearings. From Swiss highlands, different descents into valleys, meltwater ponds, ski settlements, villages and open lowlands; adjacent mountains are scenery or separate route terrain, not arbitrary blocking ridges. Preserve honest geography. 
- [ ] Multiple legitimate naturally completed runs per region (including cardinal and diagonal headings on radial stages), distinct destinations, kilometers where geography merits, no movement timeout. No one route or score injection used to fake completion.
- [ ] True physical target density and sparse placement. 100+ distinct, recognizable, material-appropriate objects; wildlife appropriate to habitat. Distant targets remain parked until collision tiles load and near tire; then fully physical.
- [ ] Ground PBR multi-scale normals, roughness and height/parallax detail; physical macro relief matches colliders. Snow compaction, mud trails, splashes, live lava and physical/visual distinction documented.
- [ ] Fifteen tires in true nominal scale from 360g/0.415m child bicycle to 4700kg/~4.03m mining carcass; fixed comparison framing, convincing giant-vs-cow size and finite momentum; do not inflate meshes to fake differences.
- [ ] Long Avalanche Mountain and other extended arenas: 100/300/500 true physical releases, actual hit/score ledger, natural settlement, no cinematic camera hijack. Renderer and CPU/memory profiling; 500 tires are not a GPU performance claim until measured.
- [ ] All new worlds integrate into one user entrypoint, save/score gates tested on actual natural attempts. Evidence includes source SHA, trajectory, render and limitations.

### v0.4.3 — Safe camera operator and true-scale garage
- [x] Exact focused integrated native and actual public browser default, film and Skate tests; actual all-15 fixed-eye garage views and all45 verified stock/custom/elite cards.
- [x] Low ground-relative independent camera spring and obstruction safety, fixed true-scale human-eye READY/Chase, manual camera modes preserved, stable no per-hit Avalanche cuts. Optional native film look off by default, real motion-vector blur only on supported native quality, reduced Web grade without fake motion blur/DOF.
- [x] Historical v0.4.3 preview published through the existing release gate; superseded by verified public v0.4.4.
- [x] Public immutable v0.4.3 version-tag release remains available.
- [ ] Vegetation pop-in/particle overhaul, individual photographed/scanned tire replacements and full authentic source scenery remain future separate gates; no optional Close Action candidate included.

### v0.4.4 — Reversible feature review and exact release
- [x] Persistent reversible experimental backend settings with existing normal settings and earned career retained. The five new review switches remain off unless selected; these are not blanket default visual upgrades.
- [x] Exact production 273-suite native registry, actual browser career/end/retry, Windows/Linux/Apple Silicon packages, Pages deploy and immutable public release all passed; independent actual public package bytes matched hashes.

### v0.4.5 — Interaction correctness hotfix (verified public)
- [x] Actual focused combined source tests: 323 checks covering interrupted real charge input, ordinary timing/navigation, near-collinear camera and Garage context. Exact prior result/physical behavior and profile witnesses remain intact. Three appended registry tests also passed when run through the new runner (111 checks; overlap with focused proof).
- [x] Exact complete 276-suite native registry with all original 273 cases and trace policies, actual exported browser terminal/retry and Windows/Linux/Apple Silicon package gates on the same candidate (production #72).
- [x] Public promotion, immutable tag release, live Pages and all three public download checksum verifications passed. No optional visual, practice or Garage layout experiment enabled by this release.

### v0.4.6 — Garage inspection & optional menu-controller lifecycle (candidate)
- [x] Independent actual headless combined controller/Garage source replay 18 arms / 1,329 assertions, actual 15-class geometry and 54 HUD / 18 route witnesses; separate native CPU Vulkan central-arm full GUI technical evidence 38 checks / 14 real PNGs. Controller remains default off; explicit Garage Detail begins in True Scale.
- [ ] Exact same-candidate formal 308-suite registry with original 276 order and trace policy unchanged; actual exported Web Detail / restore / reversible query flags / saved preferences, natural career terminal/retry and desktop packages.
- [ ] Production-equivalent preview green, user-facing reversible switches documented, new version-matched showcase edited from actual well-selected gameplay footage (not stale/inert footage), then exact main/public release and Pages byte verification. No unaccepted Studio art/terrain/particle changes promoted.
- [ ] Physical controller hardware validation before default enablement; ordinary keyboard/mouse remains supported.

### v0.5 — Photorealism and visual acceptance
- [ ] One accepted Irish visual slice: credible sun/exposure/sky, scanned PBR vegetation/rocks/ground, varied geometry, scale, silhouettes, rich textures and no cartoon-neon palette. Before/after same-pose native renders and moving footage.
- [ ] Apply distinct, reference-grounded visual language to all mountains; smooth LOD/streaming, atmospheric horizon, no obvious repeated patterns, credible tree/wildlife anatomy and animation, snow/lava/ponds live and detailed.
- [ ] **Cinematic physical lens package:** continuous 24 mm landscape / 50 mm action / 80–85 mm close-up focal and focus transitions; subtle calibrated barrel/pincushion distortion, radial chromatic aberration, projected and occlusion-aware sunlight flare, glare and lens dirt, with individually adjustable or disabled effects. Keep HUD sharp and unaffected; clean optics for wide establishing views. A renderer-compatible native solution must include a lightweight Web fallback and reduced-motion/comfort controls. Do not claim real optical ray tracing. Evaluate actual moving gameplay, not static aesthetic filters.
- [ ] **Repeatable critical visual/gameplay review:** in each environment capture matched launch, rolling ground contact, actual impact and aftermath, aerial/drone and distant landscape frames at fixed settings; compare to real references, look for flat shading, repeated tiling, silhouette/geometry errors, asset scale, seams, lighting/sky, tires floating/clipping, material-specific particles and exaggerated blocks. Put every demonstrated shortcoming in the backlog; repeat on shared cross-region launch routes and multi-sector terrain, not just the showcase spot. Capture exact source, renderer, camera, contact and score; staged impact fixtures must be labeled separately from ordinary runs.
- [ ] GPU shadow aliasing/grass flicker, anti-aliasing, texture crawl, post-processing, DOF/bokeh, exposure and motion checked in actual desktop gameplay; low quality fallback remains functional.
- [ ] Real-device benchmarks on specified GPU/CPU at 1080p High: target 60 FPS average, p95 ≤20ms, p99 ≤33.3ms over ≥60s; report 1% lows, VRAM and scene settings. Separate Web target 720p/30 FPS on agreed device, p95 ≤40ms. No hardware claim from software rendering.
- [ ] Complete representative screenshot board plus clips with owner approval of visual direction; art provenance and licenses reviewed. Test performance before adding plugins. See [AAA review](godot/AAA-QUALITY-ROADMAP.md).
- [ ] Class-specific premium sidewall art: fifteen visual identities and two collectible liveries plus stock each, charcoal stock rubber, live neutral-lit 3D inspection with readable thumbnails; preserve PBR tread and carcass, validate native/Web art. [Tire customization](godot/docs/TIRE-CUSTOMIZATION-ROADMAP.md).

### v0.6 — Physics and career
- [ ] Fifteen class meshes, SI dimensions, inertia, contact behavior and progression; verify different handling and physical impact. Rigid contact envelope remains until true hollow/compliant collider prototype passes actual stability, CCD, energy and performance gates.
- [ ] Representative 120Hz tests across all classes, no unexplained bounce/stops or artificial acceleration. Surface contact, drag, material-dependent friction, tractable snow/water and destructible props; actual physical indentation only if stable/bounded, otherwise clearly visual.
- [ ] Real finite-mass and articulated non-graphic wildlife responses: after a qualifying hit the animal stays down as a physical obstacle for that stage, with no recovery/respawn across throws and no repeat points; full stage reset restores the world. Replay and impacts retain momentum and score invariants.
- [ ] Earned clean career from fresh save across all six mountains; real hit-and-score quotas (3/4/5/6/7/8), unlock 15 tires, mastery and legendary progression; no seeded history counted as end-to-end.
- [ ] Five consumables and five special variants actually tested on geographic Everest and other eligible content, single charge/lock behavior, clean mode cannot use powers. Balance challenges, records and medal goals; no paid power.
- [ ] Separately earned equipment fittings (chains, studs, traction/reinforcement variants) only in post-mastery replay or developer sandbox, not clean career; actual surface handling differences, visual geometry and bounded cost tested. Cosmetic liveries never affect physics.

### v0.7 — Modes, camera and complete UX
- [ ] All seven Trials and all five Avalanche maps have sufficient content and visual identity, distinct objectives, reliable scores, local records, results and replay/retry. Creator terrain editing/layout import/export works and handles invalid inputs.
- [ ] Cinematic director predicted contact, clear subject framing, 4s orbit and smooth return, manual drone and C controls, stable camera/no clipping or repeated hijacks, comfort mode. Target ≥95% framing samples and meaningful camera clearance.
- [ ] Replay scrub/speed/free cam and genuine 5–15s UI-free clips with authorized audio; no simulated substitution for recorded gameplay.
- [ ] AAA-style main menu, visual garage with 3D tire display, HUD gauges and impact/combo icons, contextual hints, mode-specific clarity, no UI blocking world; map every screen, validate the entire click flow from launch to results and back.
- [ ] Garage livery preview/equip, visible lock and earned states, persist per-tire selected cosmetics; conditional post-mastery fittings and session-only developer unlock badge. Verify selected visual is the one rendered during gameplay.
- [ ] Audio mix across all materials, speed, impact, wind, weather, UI, slow motion and 500-tire effects; actual hardware listening, bounded voices and no clipping.

### v0.8 — Feature complete
- [ ] Original brief cross-checked against later decisions, all must-have requirements implemented or explicitly superseded in [design traceability](godot/DESIGN-TRACEABILITY.md).
- [ ] First-ten-minute tutorial test, consistent navigation, controller/keyboard/pointer, remap, focus, scalable HUD, color-independent indicators, captions, independent audio, comfort and reduced motion.
- [ ] Profile saves, reload, recovery and local achievements; no corruption or progress loss; no forced sign-in. Test all screen layouts and input devices.
- [ ] Optional offline daily challenges and additional cosmetic/challenge content once core features are complete (base livery system promoted to v0.5–v0.7). Online accounts, multiplayer, public leaderboards, UGC moderation, monetization and other platforms are separate post-1.0 product decisions unless explicitly promoted.

### v0.9 — Release candidate
- [ ] Repeat all native, actual browser and full clean-career gates on one exact frozen source. Repeated launch/reload and long-run stress, no P0/P1 crash, gameplay blocker, severe visual defect or progress loss.
- [ ] Actual GPU, supported browser, supported native install/launch and audio/input user tests against agreed target devices; Windows, Linux, and macOS ARM64 compile/package/architecture verified, install/launch when hardware available. Transparent limitations and supported specs.
- [ ] Balance route challenge across all classes, novice usability (target 4/5 users can launch/understand gate in 60 sec), accessibility and controller checks; final content/art/license audit.
- [ ] Reproducible packaging, SHA256 sums, immutable tagged release, verify Pages deployment and all download links, complete showcase README with genuine screenshots and version-matched documentation.

### v1.0 — Ship
- [ ] No unresolved critical/high-impact release issues; owner signs off on real hardware visual and gameplay experience.
- [ ] Exact candidate CI green and all v0.9 evidence reviewed; version bumped once, permanent release with checksums, verified playable Web version, player-facing changelog and supported hardware notes.
- [ ] Only after verification: announce release and start post-1.0 roadmap.

## Rendering technology integration track

Owner approved the technology work on 25 December. The detailed [technology sources and integration criteria](docs/RENDERING-TECHNOLOGY.md) are the implementation reference. Integrate the listed technologies directly in parallel development branches, with actual before/after comparisons. There is no separate evaluation-only step or owner approval gate for development integration. Preserve a playable browser fallback and verify stable physics, licensing, packaging and performance before publishing.

| Target milestone | Integration | Acceptance |
| --- | --- | --- |
| v0.4 | Terrain3D 1.1 + native adaptive terrain | Official compatible release; surveyed/physical mesh agreement, actual natural tire trajectories, close/far LOD, displacement visual only where necessary, actual A/B and no regression; portable Web fallback. |
| v0.4–0.5 | ProtonScatter / native MultiMesh-HLOD vegetation; Spatial Gardener alternative | Deterministic varied habitat placement with existing CC0 scanned art, actual sparse physical scenery, measurable draw count and LOD; no unlicensed demo assets. |
| v0.5 | Physically motivated atmospheric sky and volumetric cloud implementation | Controlled Forward+ sky/exposure/haze and actual moving-camera comparative footage; credible mountains and balanced lighting; safe Compatibility fallback. |
| v0.5 | Poly Haven / ambientCG art pipeline | Real-scale PBR normal, roughness, height, albedo and verified licensed scans/HDRIs, source register, before/after materials and model QA. |
| v0.5 | RenderDoc + Godot Visual Profiler | Native GPU frame debugging on supported hardware, frame-cost and shadow/material/LOD diagnostics, repeatable 60-second routes and separate Web metrics. Software probe cannot pass hardware acceptance. |
| v0.6 | Voxel Tools localized terrain integration | One bounded true overhang/deformation feature with streamed colliders, actual stable contact/score and memory comparison. No full-map replacement unless clearly beneficial, with separate web fallback. |
| v0.5–0.7 | Godot Forward+ built-ins and camera/FX | Physical lights/cameras, TAA/FSR2 comparison, controlled SSAO/SSIL/SDFGI/SSR and fog, stable sky-to-ground lighting; validated lenses, particles, replay and comfort. |

No paid plugins or commercial asset subscriptions are assumed. Pin and audit add-on versions/licenses before redistribution, preserve exact source and asset provenance, and gate all runtime changes on native and browser tests.

## Release discipline

- Keep the existing public release playable while staging, and preserve old release tags/artifacts. Work in independent feature branches; integrate and test a frozen source before promotion to main.
- Version updates are feature milestones, not arbitrary elapsed time. Patch releases (e.g. 0.3.1) fix regressions without silently changing the promised scope. Larger features wait for the next milestone; they do not hold bug fixes hostage.
- Each item closes with an actual pass/fail, exact commit and trace or screenshot/clip. Separate fixture/seeded eligibility from a natural run. Distinguish software renderer screenshots from real GPU visual/performance evaluation. No skipped test counts as a pass.
- Source of truth: this version plan; detailed [design traceability](godot/DESIGN-TRACEABILITY.md), [AAA quality gates](godot/AAA-QUALITY-ROADMAP.md), [build/deploy guide](DEPLOY.md), [player-facing README](README.md). Historical Babylon.js plans remain in archived Git branches.

