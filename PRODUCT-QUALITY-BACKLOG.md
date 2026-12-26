# Tire Chaos: autonomous product quality backlog

**Product owner:** Dan Seeker · **Updated:** 25 December 2026, 22:41 CET · **Scope:** all modes, both renderers, every screen and release artifact. Companion to [ROADMAP.md](ROADMAP.md), [AAA visual/engineering roadmap](godot/AAA-QUALITY-ROADMAP.md), and the [photo-driven benchmark](godot/docs/PHOTO-REALISM-BENCHMARK.md).

**North star:** a premium, physics-driven downhill spectacle. The player chooses a tire, route, direction and energy; terrain and physical consequences create surprising, long, varied runs. Every mode should be satisfying to learn and difficult to master, not merely a working developer demo. Desktop Forward+ is the visual reference; Web is a deliberate lower-cost experience, not a different set of game rules.

## Release train & evidence rules

No version increase merely because source exists or an isolated fixture passes. Every feature has acceptance criteria and a named evidence level:

| State | Meaning |
|---|---|
| Backlog | Not implemented / needs evidence. |
| Implementing | Isolated branch; not part of public game. |
| Fixture passed | Real engine test of a bounded mechanism, not full level. |
| Integrated | Changes merged on the same candidate SHA; broader gates still pending. |
| Release-ready | Whole candidate passes the applicable native, actual browser, export, UX and evidence gates. |
| Shipped | Exact commit deployed, release artifact accessible, and smoke test verified. |

| Train | Deliverable and release gate |
|---|---|
| **v0.3.1** corrective preview | Remove chunky rolling debris, stabilize Web shadows, read-only developer unlock. Published after exact native, exported browser, desktop + arm64 gate and verified public deployment. |
| **v0.4.x** world & player control | Full geography and free exploration; scale-correct tires; long Avalanche; branching routes; skill-based launch UI; collectible rings; mode tire selection. Release a coherent tested increment as ready, not one enormous unverified merge. |
| **v0.5.x** visual quality | Photo-led whole-map compositions, terrain detail and material quality, life/atmosphere, native GPU visual/temporal evidence; optimized Web fallback. |
| **v0.6.x** physics & progression | Persistent and movable targets; material-specific response; per-tire 3×3 customization; validated fittings, earned unlocks, mastery and all applicable powers. |
| **v0.7.x** complete modes & polish | All mini-games, Creator, cameras, audio, HUD and navigation reach gameplay/UX acceptance. |
| **v0.8** feature-complete alpha | Full scope reconciliation, accessibility, device inputs, content variety, balance, data migration and recovery. |
| **v0.9** release candidate | Real device frame-time/performance, external playtest, bug burn-down, reproducible artifact/release. |
| **v1.0** launch | No known critical defects, versioned Web and desktop releases, actual desktop acceptance, compelling press kit and clear controls. |

## P0: immediate player-facing fixes (parallel lanes)

**26 December actual follow-up:** see [core v0.4 release checkpoint](ROADMAP.md) and [seven-area visual evidence](godot/docs/PHOTOREAL-ITERATION-2026-12-26.md). The real exported Web screenshot audit found missing font glyphs, an outdated eleven-mode start caption (actual hub has 12), and an opaque carton impact dust cloud obscuring the tire; isolated fixes and exact actual UI/cinematic review are underway. Keep hardware performance separate from software screenshots. An independently verified exact 271° natural arch launch preserves actual solver excavation, fragments and score; full unified gate now reruns 259 suites.

| ID | Task | Current evidence / acceptance gate |
|---|---|---|
| Q01 | Browser shadow flicker & rolling particle size | Stable candidate: strip oversized continuous grass/soil blocks, preserve fine dust and genuine impacts; stable projected Web contact shadows and AA. Verify moving grass/tire in real WebGL, native unchanged; user GPU follow-up. |
| Q02 | DEV sandbox | Stable candidate: `CHAOSDEV` all tires/stages only in session; actual keyboard fixture passed, verify Web and public release; toggle off restores original save byte for byte, no leaderboards. |
| Q03 | Mini-game tire choice | Source/test candidate: normal earned selection actual 41/41 physics checks and genuine Heavy Truck 1,310-point/16-chain record separately from legacy. Bowling/Curling previously hard-coded 20/10 kg; advanced 8–30 kg. Integrated real Avalanche selector: 22/22 bounded QA, actual 100 × 4,700 kg bodies launched, safe preset grid and separate records; 300/500 capacity geometry is not performance proof. Incompatible selections explicit. Full chosen-class normal Summit run remains pending. |
| Q04 | Skillful launch UX | Standalone widget integrated, 23/23 actual GUI input checks; mode integration 11/11. Actual minimum neutral Bowling 0 pins, Curling 0, Ring miss versus aimed successes. Neutral Golf/Artist previously won automatically; authored offsets corrected and verified20/20: weak neutral misses vs deliberate success. Actual 18-hole Golf, five Artist and all eight Ring stages completed physically. Bowling/Curling full60/60; native mouse 720p verified. Improve dial size and slim dock after real screen audit. |
| Q05 | Avalanche mountain descent | Integrated candidate: real normal 100-tire run 18/18, 434 m starting elevation, 1.458 km travel, 127.2 km/h peak, all 100 airborne/74 tilt-tumble, 28 actual hits and 5 chains, 139.94 s natural settle. Manual C unchanged. Audio import limitation on first run; clean audio-enabled and native visual recheck pending. 300/500 after measured performance. |
| Q06 | Optional collectible routes | Integrated fixtures: +250/ring with 2–3 ground chain +350, 5 aerial +750, ramp +180. Actual isolated Jolt rollout 33/33; real Swiss10 m/Everest30 m terrain-triangle fixtures 18/18, 3,280 points both, no hit quota. Full regional natural stage routes and actual visual/audio review pending. |
| Q07 | Real movable ordinary props | Integrated bounded Jolt fixture: crate finite body, breakable moving fragments inherit momentum; steel barrel moves and dents rather than bursts. Full stage multi-hit, collision shape/visual mismatch and reset audit pending. Visual dents are not yet a complete deformable collider. |
| Q08 | Persistent animal physics | Integrated candidate: actual full career 31/31 sheep, measured solver momentum/displacement, next throw physically contacts same downed body (no duplicate score), full reset standing; seven legacy momentum traces validated and focused angled motion/post-settle 21/21. Full corrected legacy and integrated regression pending. |
| Q09 | Surprise target variety | Integrated candidate: 13 distinct whimsical regional models in addition to prior catalog; audit actual physical distribution all routes not only screenshots. Distinct masses, colliders and debris material; varied sparse targets, habitat-correct wildlife; count real placed instances. |
| Q10 | Tire identity & customization | Integrated UI/catalog fixtures: 15 classes × 3 liveries × 3 fitting states = 135 combinations. Stock neutral, two class-specific premium designs, two functional fittings; colored catalog thumbnails, live 3D preview, save/migrate, independent selections. Actual Jolt mechanical fitting28/28, composed198 checks, full real Irish DEV Garage→launch14/14: mini-car chains mass8.405kg, actual grip and recordless profile. Real matched moving-crate stud threshold15/15 with energy/momentum conserved, no scoring multiplier. Actual 720p Garage shows colorful locked live preview and real chain geometry; card thumbnails still too beige/small, redesign underway. Full measured stages pending. |

## Complete mode audit matrix

Audit the **12 actual hub cards**, not just the campaign. For each, save a screen capture of entry/READY/aim/in play/results/settings, verify keyboard/mouse and return navigation, real default failure/low-power behavior, a genuine skilled success, meaningful choice of tire, invalid selection handling, reset/retry, and score/save integrity. Test several intentional misses and boundary cases, not only golden paths.

| Mode | Specific defect / autonomous improvement to investigate | Real-play acceptance |
|---|---|---|
| Descent / career | No forced finish line, direction choice, safe early terrain, path variety, sparse meaningful targets, hit quota + rewards; six worlds, mastery and unlock balance. | Multiple natural runs including low skill/missed targets, successful score/hit milestones, true rest or valid map exit, no score without actual event. |
| Avalanche / Tire Storm | Long summit, steep build-up and progressively rougher terrain; grid clearance, no camera jumps, real target zone. | 100-tire actual run, peak speed/airtime/real impacts; 300/500 load benchmark and record validation; C changes camera only. |
| Bowling | Fixed catalog tire and trivial defaults; make selecting power/aim and tire strategy matter. | Neutral low-power release non-strike; correctly aimed real strike/spare; pins move and settle; all rounds, result and return. |
| Curling | Fixed tire, potential turn/aim exploit; conservation and surface grip. | Both players have clear turns and low/misdirected shots can fail; real collisions affect closest-to-center scoring, reset and tie. |
| Chaos Creator | Legacy tire list; tool placement and launch affordance. | Create/edit/save/reload a challenge, placed targets physically respond, all controls discoverable; recordless arbitrary sandbox. |
| Tire Lab / Tutorial | Legacy experimental presets intentional, tutorial should teach launch, camera, scale and impacts rather than present debug controls. | Complete tutorial without outside instructions, safe demonstration and transition to career; replay/skippable tutorial. |
| Dizzy Derby | Fixed wheel/ragdoll size, goal tuning, long-run camera. | Real angular momentum and articulated passenger, different tire strategy, compatible fit explicit, no default victory. |
| Ring Toss | Fixed ring, target and presolved aim; physically meaningful bore and target fit. | Actual hollow carcass clears or hits pole, different aim and strength, correct scoring once, moving target, incompatible tires explicit. |
| Tire Golf | Fixed tire and easy preset; golf-inspired aim/power, bunkers/rough, shot reset. | All 18 holes reachable through real shots; neutral low-power is not an automatic hole; birdie/par/bogey and total score correct. |
| Avalanche Artist | Fixed one-tire launch and trivial domino presets; more dramatic, genuine chains. | Neutral low-power no automatic chain completion; aim/power leads to cascading physical contacts; score unique real events. |
| Speed Demon | Stage-fixed tires and short/easy routes; downhill acceleration, ordered gates and time record per legitimate loadout. | Missed or reordered gate cannot win; varied natural routes, selected tire's handling and real speed, fair scores/records. |
| Free Exploration | User-controlled tire and launch position; safe surface and full 360° movement, no record mutation. | Choose all 15, every map, safe reposition and boundary rejection; save untouched; no dead-end navigation. |

## Environment and art acceptance grid

For each region compare a reference photo at comparable altitude/view direction and **actual native** close/medium/wide in-game shots; sample multiple azimuths/distances including paths no camera fixture selected. Do not equate imported DEM or a prettier shader with photorealism. Verify physics data and actual rendered location. Evaluate shadow temporal stability, texture repetition, geometry silhouettes, grass/tree realism, lighting/exposure, weather, horizon and movement. Attach evidence, defects and before/after same-pose frames.

| World | Distinctive shot/route goals |
|---|---|
| Industrial tutorial | Real workshop/concrete, believable structure scale, readable setup/tutorial, breakable small props, practiced impact. |
| Irish Highlands | Soft green grass/muddy banks, natural hills, hedges, varied partially buried stones, real farm/woodland animals and buildings. Broad branching routes, gentle early learning. |
| Dolomites | Real survey cliffs/ridges and fractures, not rounded waves; stratified rock faces, scree/forest boundary, whole-map detail and 360° summit launch. |
| Caldera | Rough basalt, weathering, emissive/living lava, heat/smoke/vapor and real tire heat consequences; no flat repeating horizon. |
| Swiss Alps | Long diagonal routes to plains/villages/resorts, snowy peaks and meltwater ponds that splash but don't terminate run; varied slopes, tracks and vegetation. |
| Everest | Actual rugged geographic relief/cliffs, kilometers of real space, dangerous descents, powder, avalanches, huge drops and tire tumble; real safe world streaming and crash/recovery. |

## P1–P2 system quality tasks

- **UX-01 Complete screen inventory:** actual 10/68 exact-source native normalized Bowling/Ring READY/aim/in-play/pause/results plus six earlier exact Garage screens, not yet full matrix. Native pointer controls verified; UI dial/dock hierarchy and tiny Garage thumbnails need improvement. title/hub, garage/15 tires and customization, stage/route select, every READY/in-run HUD, settings/pause, results/restart, confirmation/locked state, accessibility, DEV. Capture contact sheet at 720p, 1080p and ultrawide; zero clipping/overlay obstruction; understandable labels and focus, click/keyboard/controller/device prompts, back path from every state.
- **UX-02 Design system:** common typography, color semantics, animation easing, physically meaningful speed/impact/combo gauges; premium 3D showroom, no debug tables, screen-space-safe HUD and minimal in-run obstruction; user-adjustable motion/intensity.
- **PLAY-01 Balancing:** per-tire launch tuning based on actual mass and scale; challenge progression target hit counts/speed/route mastery; simulated distributions over neutral, novice, skilled and intentionally invalid shots. No guaranteed win, one forced path, or grind by repeatedly farming one target.
- **PLAY-02 Goals/feedback:** unique physical-hit ledger; ring/airtime/distance points distinct from hits; visible objective progression, clear reward and unlock reasons; score breakdown, streak and restart behavior.
- **PHYS-01 Contact matrix:** real tire × surface × prop tests (light/heavy, small/large, glancing/center, slow/fast); mass/inertia/restitution/friction verified; airborne angular dynamics, credible exaggerated impacts, meaningful hard/soft response; debris momentum and rubber flecks, no invisible obstacle.
- **PHYS-02 Deformation:** separately assess actual SoftBody3D vs stable mesh dent/compliance approximation, written collision/performance limits; real snow depth/ruts and water/lava response; dynamic objects maintain state between throws.
- **ART-01 Terrain:** Everest opt-in now renders every 66,049 actual 30m DEM post (old coarse max vertical error125.93m). Actual matched six-view renders only modest visual improvement; not default. Next georeferenced real satellite snow/rock/debris and authentic geological PBR/horizon. Preserve actual geography, linear/angular alignment, multiresolution terrain/colliders, cliff geometry, world-space material variation and relief, weathering/no obvious tiling, reliable stream LOD and horizon. Licensed source attribution and asset budgets.
- **ART-02 Props/vegetation/wildlife:** high-quality licensed PBR geometry/anatomy, scaled placement and biodiversity, animations and appropriate spatial sound; distinguish near interactive objects from distant decor; no repeated uniform rock/wall blockers.
- **ART-03 Rendering:** physical light and sky, plausible camera exposure, native temporal AA / contact AO, shadows and motion tests with actual GPU and explicit renderer; Web camera-stable ground shadows, mobile/desktop quality fallback. No misleading comparison from synthetic art or software-only GPU claim.
- **FX-01 Surface and collision feedback:** fine particles sized to tire, rubber bits from hard hits, snow plumes/compaction, mud tracks, water splashes/drag, lava activity/heat; different impact types have recognizable sound and visuals; measurable emissions/quality scaling, no dust blocks or massive GPU spikes.
- **CAM-01 Cinematography:** handover follow/close/orbit/drone/aerial, collision-safe shots, close 50–80mm-equivalent cinematic focal feel/DOF, wide landscape infinite focus feel, 4s impact sequence restoring player camera, avoid repeated interruptions in storms. Real moving captures and accessibility toggle.
- **SND-01 Audio:** audit found both measured Swiss/Everest lacked normal descent sound wiring. Integrated real Jolt contact Foley fixture13/13, one landing after actual airborne state, terrain-bank transitions and pond entry wiring; full audio-enabled regional run pending. Preserve liked existing sound, expand material hit, rolling, tire types, wind/weather/water, gates and UI feedback. Spatial priorities, mix ducking, listener/camera handoff and mute/volume persistence; no copyrighted media without authorization.
- **SAVE-01 Data/guardrails:** profile migration, valid choices, earned unlocks and save recovery, no score/record mutation in DEV/Explore/practice, no midrun loadout cheat, stable offline/local storage and Web refresh. Verify byte-level or semantic save comparisons.
- **PERF-01 Performance:** capture renderer/device details, startup/import/web loading, native 1080p high target 60FPS mean with p95≤20ms/p99≤33.3ms over representative 60s; frame-time distributions and memory/VRAM, plant/prop streaming, 100/300/500 storm budget, fallbacks and no stutter/out-of-memory. Real GPU approval deferred until measured hardware.
- **QA-01 Automation:** per-mode natural success and intentional failure, camera/navigation, pause/resume, keyboard/mouse and accessibility, score ledger/events, stress and restart; test actual Godot scene and exported browser through CI. No scripted positions, score injection or fixture-only pass substituted for normal gameplay; explicitly labeled staged fixtures permitted for mechanical proofs and marketing.
- **SHIP-01 Distribution:** build exact tested SHA on GitHub Actions, permanent Windows/Linux/Apple Silicon artifacts and Web deploy, matching version/tag/hash; no Mac launch gate for preview per owner. Validate real public URL and artifacts; keep last known working release.
- **MARKET-01 Press kit:** actual screenshots of menu/garage/stages, real gameplay sequences with close shots and genuine physical impacts, staged initial conditions transparently identified, 720p clips and edited trailer, original art distinct from real screenshots, current descriptions/platforms/links; do not identify software renders as GPU quality.

## Weekly/continuous operating loop

1. Inspect latest merged SHA, open defects, playtest traces, actual scene/screenshot evidence and feedback. Maintain this file and version `ROADMAP.md`; actively discover deficiencies, not just react to owner reports.
2. Select the most blocking player-facing independent tasks and assign parallel agents with specific files, expected behavior, tests, and exact base. Use one render/heavy-engine lane on constrained machines; isolated lightweight tests in parallel. Do not allow overlapping scene changes without coordination.
3. Keep stable deployable while branches evolve. Checkpoint commit, raw logs and rendered evidence; mark fixture vs whole game truthfully. Merge narrowly, reconcile collisions, then rerun the full integrated scene/actual Web regression. Resolve failures instead of bypassing them. Update acceptance checkboxes and findings.
4. Release coherent increments when all applicable exact-source gates pass. Publish permanent downloads and Web; verify public release and user-visible behavior. Review quality and regressions, carry remaining work to the next version. Never quietly promote a broken or unverified candidate.
5. Update this backlog with NEW defects discovered from independent playtesting, measured performance and reference comparison. Prioritize blockers, score/physics integrity, interaction and visual quality before additional features. Stop only when launch criteria are met or the owner explicitly pauses; when resources are blocked, preserve state and retry on the next scheduled check.

**Evidence convention:** record date, actual source SHA, flags, renderer/device, natural gameplay vs controlled fixture, raw test outputs, screen/clip links, known limitations and release state. A screenshot does not prove a feature, a unit test does not prove a full level, and an exported binary does not prove live GPU quality. This is the single product-quality task index; detailed engineering and art plans remain linked documents.
