# Tire Chaos: original brief coverage and implementation backlog

Source: Dan's original Sept 29, 2025 complete design document, supplied Dec 25,
2026 as `WF - TIRE CHAOS Game - 261225-090831.md` (2,792 lines, including a
duplicated outline). This is a feature traceability register, not a claim that the
complete brief is already implemented. The original source is retained separately.
Every design area is accounted for below; mark a row complete only with evidence.

**Latest product decisions take precedence.** Godot 4.8/Jolt/Forward+ on desktop
replaces Unity/Unreal recommendations. Industrial tutorial, Irish Meadows,
Highland Run, Dolomite Descent, Caldera Run, Swiss Alps and Everest are the
current campaign, replacing the original five ten-level worlds. Do not silently
remove the old suburban, construction, ski resort, desert/old west, or volcano
challenge concepts; preserve them as expansion/challenge/sandbox content.
Swiss Alps uses four separate shallow meltwater tarns at descending elevations, with the finish beyond them. Water contact creates physically resisted splash or skip, scored ripple/spray effects and replay, rather than a terminal lake.
The core is an open mountain-sized Plinko experience: launch direction (full
360°) and force, let terrain/collisions/wind determine the route; no invisible
side walls, forced track, or ordinary mid-flight steering. Special earned
tire powers can be designed separately; trajectory assistance predicts a
short initial path, never promises a deterministic route. Going off the physical
map fails the run. The user wants increasingly photorealistic living
environments with exaggerated physics/cinematic comedy and no graphic injury.

Status: **V** verified in current base implementation / regression suite;
**P** partial/prototype; **O** outstanding; **S** superseded as above;
**L** later optional/product work, not deleted. Priority: now / next / later.

| Brief reference | Requirement | Status / work remaining |
|---|---|---|
| 11–49 | Core accessible physics action, escalating absurdity, many solutions, cinematic storytelling, free/fair and social sharing | P: launch gameplay and director; other modes/sharing/fair cosmetics O |
| 52–65 | Aim/drag and charge/release, power indication, optional gamepad/mobile, mass/friction/bounce/spin/wind/terrain | P: drag/slider/launch, terrain & inertia; actual hold-charge and gamepad O; mobile L; directional mid-flight steering S for ordinary tires; wind gameplay O |
| 66–78 | Ten unlockable distinct tire types | V: all ten physical campaign tires now selectable and earned by clears, distinct mass/tread/grip/bounce and five bounded specials: Ice low-drag ice slide, Flaming wooden pieces ignite/char/burn away, Sticky visible debris payload changes solver mass, Spring landing impulse, Rocket single intentional B boost while airborne. Practice permits all ten. No paid powers. P: further art, audio, tuning, additional flammable targets and replay effects. |
| 79–220 | Seven cinematic cameras, blending, highlights, interest scoring, replay | P: rule-based auto, launch/chase/drone/GoPro/overhead/hero/manual, occlusion, unscaled 4-second wildlife orbit, 24–35mm wide hyperfocal and 50–72mm tracked f/2.4–2.8 detail, variable aperture, stable calibrated exposure, optional subtle chromatic fringe below HUD, lens and comfort settings, optics in local replay. Native exposure/DOF fixture verified. O actual stationary GoPro with predicted hits, multi-tire interest scoring, richer shot variety/transitions, music sync, priority tags, replay scrub/speed/free camera/UI-free video export |
| 222–245 | Chain bonuses, ricochets, hoops/ramps/trick shots/perfect timing; explosive barrels, dominoes, switches, ice; five powerups | V: combo, airtime/water skip, ice, physical hoop/ramp/ricochet/timing skill scoring; all five separate earned consumables: three real cluster tires, five seconds at 0.35×, real collider/mass size, force-based loose-prop magnet, first swept obstacle ghost collision. P: balance and content. O campaign explosive chains, domino structures, switches and weighted paths (Avalanche has separate real arcade barrel bursts) |
| 248–280 | Hill Havoc Tour, objectives, boss levels, stars | S: 6 progressively extreme regions + industrial tutorial. V: stage-score/distance progression + retry/unlocks and persistent stars (1 completion, 2 at ≥115% score, 3 on stage-specific skill mission). Missions: Ireland hits/no power, Highlands trick, Dolomites jumps, Caldera no lava and distance, Swiss skips, Everest speed and distance. O more objective levels and bosses HOA lawn, demolition day, AI ski race, ghost town, multi-phase volcano finale; bring content into expansions/challenge mode instead of old forced 50-level order |
| 281–318 | Seven Tire Trials | V: all seven playable physical MVPs: Bowling strikes/spares, local two-player Curling/blocking, Dizzy Derby articulated foam dummy and axle spins, Ring Toss segmented hollow ring/real poles and moving combo, 18-hole Tire Golf (par/strokes/penalty), Avalanche Artist physical 14-depth causal cascade, Speed Demon three levels of ordered checkpoints and local times. P: authored level content, visuals, UI, expanded scoring and progression. O online competition/leaderboards. |
| 319–325 | Chaos Creator sandbox | V: editable hill drop/roughness with rebuilt collider, four placeable hazards/props, persistent displacement, repeat unrestricted launches with ten base rigid tire types; portable validated versioned layout codes. P: custom mesh sculpting, broader object library, special powers in sandbox, online discovery/sharing. |
| 326–382 | Tire Storm Avalanche, flagship | V: budget grid placement/rotation and per-map local layouts, five-tire preview, countdown, wave/dump/V/spiral releases, 100/300/500 physical tires, causal multipliers, crate halves and arcade barrel pulses with rigid fragments, five different Factory/Urban/Mountain/Beach/Cosmic arenas with actual terrain/hazards/drag/gravity; coverage/efficiency, local records across scene restarts. Native 100 and headless 500 capacity verified, not GPU FPS. P: art, varied destruction, achievement progression and camera. O online sharing/leaderboards/export. |
| 383–388 | Daily Destruction | O: 24-hour challenge, attempt cap, ranked rewards; requires backend/secure scores |
| 389–403 | Tire Wars multiplayer | L: turn-based/simultaneous, tire tag, king of hill, co-op duo/chain/boss; authoritative validation |
| 404–503 | Engine/architecture, physics, prediction, destruction | S Unity/Unreal components; P Jolt rigid hybrid, mesh terrain/static shape collisions, configurable tire physics & short heading, dynamic chunks. O: actual approximate trajectory (uncertainty), force-dependent damage, joint-held authored fracture, special runtime fracture, tire trail decals and varied surface effects |
| 503–667 | Camera director architecture | P: GDScript director, lens/DOF/fringe and motion accessibility, camera and optics trace, four-second live impact orbit and replay. O weighted candidate interest 0.1s, look-ahead ~0.5s, predicted impacts, fixed stations, multi-tire targeting, audio mix transitions |
| 668–775 | Avalanche scaling | V: actual pooled 100/300/500 Jolt bodies, off-map cleanup and reuse, bounded shared geometry, causal scoring independent of camera and documented physics benchmarks. P: sleep/LOD and profiling in actual hardware, memory budgets, real GPU FPS at all counts. |
| 776–833 | Save system | P local score, furthest stage, derived earned ten-tire garage, completed stage stars. O player stats/name/playtime/launches/destructions/perfects/avalanche/chains/favorite camera, per-level campaign best, skins, shared maps/layouts/replays; local Avalanche/Trials best and Creator layout already exist, control and additional camera settings; F12 settings versioned separate config implements master/impact/rolling/ambience and three real render quality profiles, with lens/comfort controls wired to the active optics director; robust versioned campaign save/migration, cloud sync L |
| 834–863 | Scoring rules | P target points, combo capped 5x (current prototype design), chain bonus, distance, airtime/water style, fixed deflection ricochet-to-hit, precise timing, physical hoop/ramp. O additional speed/clean/style scoring, difficult target bonuses and final score summary. Verify new exact balance against original 3x universal, 10x Avalanche, not blindly stack conflicting multipliers |
| 864–971 | Softbody deformation flagship | P campaign now reads actual Jolt normal impulses into two contact-plane-local shader patches, 3.7% settled/5% light support, tested 25% wall / 31.7% hard landing deformation with asymmetric bulge, 6.5% bounded recovery overshoot, contact-plane visual support and replay pose; ten hollow shells maintain geometry. Hybrid renders shape only, rigid collider stays unchanged. O true solver soft-body stability (four of five experimental lab tires failed shape retention), up to 50% exaggerated extreme squash, collision-coupled compliant geometry, dented barrels/bending splinters/fabric, camera-aware 5–10 true bodies max, scalable fallback |
| 972–992 | 60 fps target, PC/mobile | P chunked MultiMesh/LOD + bounded debris, 120 Hz physics and software renderer QA. O real 1080p midrange GPU profiled 60 fps, pooling, occlusion, streaming, texture budgets and scene-quality profiles (three native resolution/MSAA profiles V); mobile 30–60 fps L |
| 993–1059 | Art/FX/assets/animation | P calibrated matched HDRI sun, photometric aperture/shutter/ISO, AgX, shadows/SSAO/SSIL/air perspective, real-world PBR ground scans with multi-scale anti-tiling and triplanar rock; regional calibrated skies, limestone/scree Dolomites, volcanic dark rock, Swiss tarn shore/bed materials, glacial fractured ice/snow Everest, altitude-based scanned fir and spindrift, scanned canopy vegetation, dense modeled grass and render-only horizon, authored bird flight plus six rigged textured wildlife species with habitat-aware sparse sites, actual articulated Jolt ragdoll/recovery with bone pose replay, mass-coupled equal/opposed impulse and four-second live wildlife orbit, hollow carcass with tread/sidewall/liner, physical-contact visual tread/rut intensity, wind, debris, snow/lava effects, physics-driven spray and multilevel shallow ponds with approximate optical reflection/refraction/foam, vector HUD. O additional chicken/other wildlife, biomechanics and foot placement, vegetation density/species/weather/trees, authentic alpine geomorphology with erosion, varied scalable ridge and summit silhouettes (current steep procedural folds remain visibly artificial; must revalidate all physical routes), continued terrain materials multi-scale & light, continued water optical/shores/foam quality refinement, tire wear, long-lived weather effects and actual deformation of collision terrain (visual tread/rut marks are present), sparks/explosions, per-camera motion blur/fisheye/vignette/grain, bloom/god rays/heat shimmer/lens dust (physical DOF and optional chromatic fringe V), scalable asset LOD/culling. Stylized realism S in favor of photoreal environment with playful effects. |
| 1060–1104 | Audio | V: 15 licensed recorded real-world Foley/ambience cues at 44.1 kHz PCM, five distinct material contact loops plus original Ice/Lava layers; small/large splashes, wood/metal/stone/landing, stage-specific meadow/alpine/gale/wind, spatial 12-voice pool, airborne/slow-mo and mute. Shared by Descent, Bowling/Curling, Creator, Avalanche. O: subjective audition and real hardware, glass/explosion/domino/skid/whoosh, individual wildlife vocals and positional ambient emitters, UI/success/fail, compressor/occlusion (independent master, impact, rolling and ambient mixer buses V), original authorized dynamic music and optional commentary. |
| 1104–1179 | Fair F2P monetization | L cosmetics only, earned vs paid distinction; optional ads/reward/disable, cosmetic currency Lug Nuts, optional seasonal pass, price and forecasting reconsidered before launch, no pay-to-win |
| 1180–1309 | Marketing/distribution & viral clips | L teaser/trailer/social/Discord/demo/Steam/itch/Epic targets, launch press/influencers, postlaunch events/community, highlight export/sharable clips first. No accounts/transactions or third-party outreach until authorized |
| 1310–1441 | Roadmap | S old calendar estimates; P vertical slice/campaign prototypes, O playtest performance/content gates, Avalanche production maps and destruction variety, polish all camera and replay systems, alpha/beta/desktop export, postlaunch |
| 1442–1552 | Team/outsourcing/budget | L planning estimates and role requirements, revisit separately; no spend/hiring implied |
| 1553–1588 | Build targets | P desktop-first native Godot prototype; O Windows/Linux/macOS builds, minimum/recommended real hardware and build size, Steam/itch packages; mobile/console/VR L |
| 1589–1645 | Risk mitigation | P script/physics traces and tests, clear scope; O GPU/large physics performance, stability/crash recovery, asset licensing/QA, market/team/legal review |
| 1646–1769 | Brand/business/metrics/legal | P orange/charcoal/blue accent HUD with display type; L full logo / tagline / press kit, marketing KPIs & business entity, trademark/asset/IP/license and agreements before launch, analytics consent/privacy |
| 1770–1797 | Accessibility | P readable UI, pause, replayable tutorial, mute, independent audio buses and persistent desktop performance presets, keyboard-accessible F12 modal settings. O colorblind filters, shape cues/high contrast/scalable UI, captions/audio visuals/mono, remapping/hold toggle/assist/one hand, easy-normal-hard score thresholds, always-on guide & UI toggle; test with users |
| 1798–1825 | Moderation | L when online/UGC: pillars, reporting, review, appeals/bans, community policy, anti-cheat/privacy |
| 1826–1955 | Differentiators/MVP vs polish/FAQ | Preserve cinematic director, Avalanche, deformation, fair F2P and sharing as pillars; MVP quality before quantity. P verified 100–500-tire MVP across five physical regions and all seven Trial mechanics; O broader object varieties, polished Trial content, real GPU scaling and export before claiming full spec; multiplayer/editor/mobile/VR/customization/mod later |
| 1958–1988 | Optional camera enhancements | L commentary TTS, Film Noir, broadcast PiP, community Best Shot, manual hero tags (priority tags already O core) |
| 1989–2015 | Avalanche variations | L precision 50, mixed tires, reverse/low gravity, timed, multiplayer battle |
| 2016–2046 | Further mini-games | L Tire Jump, Tire Sniper, Tire Pinball, Tire Race, Tire Tower Defense |
| 2047–2069 | Weather/dynamic environment | P wind swaying meadow, birds/grazers, ice/water/lava. O physical rain/mud, wind indicator and flight effects, snow accumulation/mass, fog response, lightning, moving platforms/pendulums/crushers/conveyors/magnets/fans, switches/gates/launchers/portals/gravity zones |
| 2070–2094 | Earned customization | L studded/hollow/lead/magnetic/pneumatic cores, XP traits (Veteran/Speedster/Destroyer), workshop rims/tread/core and share codes; no paid power |
| 2095–2114 | Progression story | L humorous light story/cutscenes, thrower characters, achievement unlocks; keep distinct earned progression from cash cosmetics |
| 2115–2139 | Accessibility/QOL extras | L Zen unlimited mode, shape cues & custom colors, interactive repeatable tutorial/pro tips, potato performance mode (core accessibility above O) |
| 2140–2159 | Monetization extras | L support-devs cosmetic bundle, themed skins, optional editor DLC; consider fair pricing later |
| 2160–2179 | Social extras | L clans, spectator reactions, Tire TV highlights/weekly votes |
| 2180–2199 | Technical extras | L Steam Workshop mods, cross-play/cloud sync, optional VR with comfort warnings |
| 2200–2240 | Outreach/ethics | L brand licensing, physics partnership, record PR, recycled skin/charity, educational facts, accessibility partnership; no actual partnerships/charity claims without review |
| 2241–2792 | Conclusion/appendices and duplicate outline | Covered above; references/terms are context not mandatory providers. Use Godot-native equivalents and verify art/audio licenses. |

## v0.2 preview implementation delta (supersedes older status rows above)
- **Navigation:** persistent Main Menu, Escape pause/resume and F8 mode picker in all eleven modes; tests include same-scene resume and switching from Avalanche.
- **Career:** fifteen physically distinct earned tire classes from light utility tires through mining haul; distinct hit and score gates, automatic READY after three seconds, optional speed/combo/distance challenges, post-campaign mastery and five consumable powers. The valley is not a progression requirement. Full mastery power support on the true-scale Everest controller is outstanding.
- **Collision and visuals:** matched tree/rock colliders, movable cobbles, photo-based terrain and scanned native vegetation. Stable grass shadows, native TAA/MSAA quality profiles, anisotropic filtering and blended shadow cascades; do not claim discrete-GPU visual acceptance until reviewed.
- **Camera:** automatic impact cuts disabled in Avalanche, C selects the persistent view. All modes include a drone formation path changing height, distance and orbit. Ordinary descent keeps the four-second wildlife impact shot.
- **Everest:** Copernicus GLO-30 native-resolution 7.68 km square terrain with 3.62 km relief and streaming physical tiles, genuine impact-released finite-mass snow debris, same earned garage/profile and scoring loop. The elevation sampling cannot represent sub-30 m cliff detail. Native and explicit Web compatibility exports remain distinct.
- **Release:** automated GitHub Pages and versioned Windows/Linux prerelease packages plus hashes. The initial v0.1 release was verified; v0.2 must pass separate native, actual browser and desktop gates before release.
- **Still open:** real GPU and audio acceptance, photo-real regional art/terrain, full mastery on geographic Everest, solver-stable hollow compliant collision and aerodynamic tuning (R&D remains opt-in), replay/export and additional original-brief features listed above.

## Ordered engineering gates

1. **Open-world slice:** six distinct environments, meaningful wide launches,
   physics-grounded camera & UI, living art/audio, clear failure/success; repeat
   headless feature and campaign tests, native screenshots and actual GPU/audio QA.
2. **Full garage + mission loop:** fifteen tire classes, unlocks and star ratings now implemented.
   Five consumable powers and physical skill routes integrated. Remaining score balancing, challenge expansion and richer interactive objects. Retain
   free/fair and player agency.
3. **Cinematic director & replay:** new high-speed Everest reveal and shallow
   pond water shot/replay, and mass-coupled wildlife collision with four-second
   unscaled live orbit. Physical focal lengths, tracked focus, bokeh, stable exposure and optional fringe are integrated. Next: stationary GoPro points, interest scoring,
   camera style/accessibility and real replay scrub/export.
4. **Avalanche MVP:** completed planning/budget, 100/300/500 tests, pooled physics,
   score and release patterns. Five distinct physical region maps, arcade barrel bursts and persistent local records integrated. Next: production art, more demolition varieties and real GPU profiling.
5. **Sandbox, 7 mini-games and challenge progression:** all seven Trial mechanics and local
   Creator playable and reachable from mode hub. Next sandbox powers,
   expanded editable content, versioned saves/statistics and challenge objectives.
6. **Production gate:** accessibility, licenses, graphical/audio performance,
   packaging, user testing. Online services / monetization / extra modes are
   explicit later decisions, not assumed implemented.

The user-visible campaign remains playable throughout. A new task is done only
when actual entry-point tests pass, traces preserve score and input invariants,
native views are inspected, and the change is committed to the dedicated Godot
branch before versioned deployment. Use actual playback for audio acceptance
and a real GPU for FPS acceptance; software screenshots alone do not prove either.
