# TIRE CHAOS: REFORGED

**One tire. Six mountains. A thousand ways down.**

Aim for the perfect collision, release your tire into the wild and watch gravity turn the landscape into one enormous physics playground. Start with a child's bicycle tire. Earn your way to monster trucks and monstrous mining tires. The route is yours to choose; what happens next is up to physics.

**[▶ Play in your browser](https://dseeker.github.io/tirechaos/)** · **[↓ Download desktop editions](https://github.com/dseeker/tirechaos/releases)** · [Roadmap](ROADMAP.md)

*Desktop-first · Godot 4.8 · Single-player & local play · Playable preview · open-world and visual development ongoing*

**[Published preview builds](https://github.com/dseeker/tirechaos/releases).** At the time this candidate was prepared, the verified public baseline was [v0.4.6-preview](https://github.com/dseeker/tirechaos/releases/tag/v0.4.6-preview). All nine exact production jobs, 308 native suites, actual browser career play, Windows/Linux/Apple Silicon packages and independent public download/Pages integrity verification passed. This source is the proposed **[v0.4.7-preview candidate](docs/RELEASE-CANDIDATE-v0.4.7.md)**, a desktop-first precision launch and cleaner Trials HUD update. All four new options are off by default. It requires the complete native and ordinary Web release gates before publication; the release links above continue to lead to the latest *published* build. Screenshots below are labeled earlier actual development captures, not a claim that the latest visuals, geographic experiments or a new showcase video are already public.

![Child bicycle tire at the Irish Meadows start, looking downhill towards wooden shelters, livestock and targets with a launch speed gauge](docs/screenshots/irish-meadows-launch.webp)

*Irish Meadows, ready to launch — actual v0.2 development preview, Compatibility renderer. [Screenshot details](docs/screenshots/README.md).*

## Set it rolling. Let the mountain decide.

There is no racing line, invisible guardrail or steering assist after release. Choose a heading across the full 360°, adjust the launch speed and send the tire into an open landscape of slopes, ridges and obstacles. Dodge a boulder or catch its edge; a ricochet can turn a modest shot into a spectacular chain reaction. Leave the map and your run fails.

- **Make every hit count.** Actual collisions, destruction and distinct targets drive career progression. Chase combos, speed, distance, airtime and optional ten-hit challenges without getting stuck in a distance-only grind.
- **Try another line.** The stage keeps your earned score and cleared targets while you take fresh shots. After a run, a three-second countdown returns you to the launch point; aim again when ready.
- **See the impact.** The current public preview follows ordinary running tires with the low, ground-relative Skate camera by default, switches to a bounded real impact orbit only on exceptional hits where enabled, and keeps manual views available with `C`. Human-eye Chase and READY framing preserve true tire scale. Watch recorded in-game highlights after the run.

![Ireland physics impact: small tire knocks into a produce tray, scoring 315 points with a visible speed and combo HUD](docs/screenshots/irish-meadows-impact.webp)

*First actual starter-tire hit at 315 points, using the default launch — v0.2 development preview.*

## The World Tour

Six increasingly extreme environments, plus an optional industrial tire lab/tutorial. Each mountain changes the way a launch plays, rather than simply changing the background.

| Mountain | What awaits |
| --- | --- |
| **01 · Irish Meadows** | Rolling green farmland, dry-stone walls, grazing wildlife and small destructible targets. |
| **02 · Highland Run** | Rough moorland, woodland encounters and steeper, branching slopes. |
| **03 · Dolomite Descent** | Rocky alpine ridges, jumps and precarious outposts. |
| **04 · Caldera Run** | Volcanic terrain, basalt rock and a lava heat hazard. |
| **05 · Swiss Alps** | Ice, snow, grass and four shallow glacial ponds where tires can splash, skip or lose momentum. |
| **06 · Everest** | A true-scale 7.68 × 7.68 km terrain sourced from Copernicus elevation data, dramatic multi-kilometer relief, tumbling and contact-triggered snow releases. |

Everest's macro-relief comes from real 30 m elevation samples. The other mountains combine authored gameplay environments and evolving geographic source profiles; the more extensive authentic scan replacements are still undergoing independent visual and physics review. The elevation data is not a climbing map, and Everest's local snow cascades are a stylized physics effect, not a scientific avalanche simulator.

## Your garage: 15 physical tire classes

Begin small, collect scores and earn medals. Tires have distinct dimensions, mass, tread and handling, including hollow visual carcasses and contact-responsive deformation. The nominal bare-carcass mass range spans **less than 1 kg to roughly 4,700 kg**; it is based on real tire categories, with selected game-tuned parameters.

| Early career | Heavy career | Mastery & legendary |
| --- | --- | --- |
| Child's bicycle, adult bicycle, wheelbarrow, motorcycle, mini car, performance car | SUV, forklift, skid steer, heavy truck, tractor | Monster truck, quarry loader, mining truck, ultra mining truck |

The current public garage uses a fixed floor-relative human eye, distance and field of view, tilting toward the actual selected tire. Small and giant tires visibly retain their real size differences. The published v0.4.6 preview adds **Detail View** for an explicit close-up and **True Scale** to restore the comparative view; every new inspection opens in True Scale. All 15 classes have faithful rendered stock, custom and elite collection cards (45 total), live 3D inspection, source-based common rubber PBR detail, independent authored tread and molded sidewall art, and a real floor/contact-shadow reference. Existing unlock rules and cosmetic/physical fitting separation remain intact. Independently photographed or scanned per-class replacements are still being developed, not included in this preview.

Earn at least two clean stars in all six mountains to unlock Mastery and the monster truck. The legendary heavyweights require further mastery achievements. Unlock optional earned arcade powers for eligible car-size tires and above, such as slow time, ghost, size mutation, tire clusters and magnetism. Clean career runs remain unpowered. The five consumable effects have been implemented in the geographic Everest update; special tire variants remain a separate validation goal.

![Career garage with rendered tire collection cards, a three-dimensional tire showcase, stat gauges and locked classes](docs/screenshots/garage-v03.webp)

*Garage design, actual earlier development capture. Later tires remain locked.*

## More ways to play

### Tire Storm Avalanche

Build a chain-reaction arena with a limited placement budget. Choose a wave, dump, V formation or spiral, then release **100, 300 or 500 physical tires** into dominoes, crates and barrels. Five arenas (Factory, Urban, Mountain, Beach and Cosmic) offer different terrain and physical hazards. Keep the camera you choose while the carnage unfolds. Compete against your own saved scores.

![A hundred black tire bodies roll toward arranged targets in the Factory Meltdown arena](docs/screenshots/avalanche-100-release.webp)

*Factory Meltdown, 100-tire dump release — v0.2 development preview, actual Compatibility-rendered game.*

### Tire Trials & Chaos Creator

Switch modes from the main menu at any time:

![Main menu with a geographic mountain hero scene and illustrated mode cards](docs/screenshots/mode-hub-v03.webp)

*Premium mode hub, actual earlier development capture.*

| Trials | Your objective |
| --- | --- |
| Bowling | Knock down pins; master strikes and spares. |
| Curling | Two-player local tactical shots and blocking. |
| Dizzy Derby | Spin a transparent tire with an articulated foam passenger. |
| Ring Toss | Loft a hollow tire over a moving target. |
| Tire Golf | Clear an 18-hole tour in as few shots as possible. |
| Avalanche Artist | Trigger a cascade from one tire. |
| Speed Demon | Race through ordered downhill checkpoints. |

In **Chaos Creator**, shape the hill's slope and roughness, place props and hazards, experiment with unrestricted launches and save or copy portable layout codes. The separate lab lets you explore tire physics without needing a career clear.

## A living, cinematic world

Photographic PBR terrain textures, changing materials, wind-swayed vegetation, birds, grazing wildlife, spatial recorded sound effects and responsive particles bring the mountains to life. Impacts transfer momentum into articulated animal ragdolls with non-graphic presentation. Surface changes affect grip; deeper contacts produce more prominent visual tire marks. Water responds with spray, resistance and skips. Contact-driven powder, visually compressed ruts, rubber flecks, mud spray and activated volcanic surfaces are being iteratively refined and validated.

![A tire throws powder on an actual Swiss slope](docs/screenshots/snow-contact-v03.webp)

*Snow effects: actual earlier natural physics capture, visual compaction only.*

![A darkened tire in flowing, bubbling lava emitting black smoke](docs/screenshots/caldera-v03.webp)

*Volcanic effects: actual earlier staged contact fixture, not a pre-rendered cinematic.*

The desktop renderer uses physically motivated lighting and camera optics, dynamic shadows, atmospheric effects and contact-driven visual tire deformation. The current public preview includes a persistent **Film camera · preview** setting, off by default. On desktop Forward+ at High/Ultra it can apply restrained film grade, selective physical focus/DOF and bounded real motion-vector blur. WebGL Compatibility deliberately offers reduced grade only, with no simulated motion blur or native physical DOF. The film look is optional and cannot turn unfinished environment art into photorealism. The browser remains the lighter edition; desktop is the intended visual showcase.

## Play now

| Edition | How to start |
| --- | --- |
| **Desktop (recommended)** | [Desktop releases](https://github.com/dseeker/tirechaos/releases). Download the archive for your system, extract it, then run the executable with its `.pck` beside it. Apple Silicon: extract the `.app` bundle from the Mac ZIP; it is ad-hoc signed, not notarized. See each release and its checksums for the exact build. |
| **Browser** | [Open the game](https://dseeker.github.io/tirechaos/) in a current desktop Chromium or Firefox browser with WebGL 2. Click Play and allow the substantial first download. |
| **Source** | Open [`godot/project.godot`](godot/project.godot) in Godot 4.8 Standard and press F5. |

The links lead to the latest *published* build; its version may be older than the development branch shown here. Use a keyboard and mouse for the best experience. Mobile, controller and device-specific performance are still being developed/tested. The published v0.4.6 preview has an optional, default-off menu-only controller review. See the [reversible controls in the player guide](docs/PLAYING.md#optional-v046-menu-controller-and-garage-inspection) for native and browser session switches.

### Next preview: optional precision launch and clear-view HUD

The proposed desktop-first v0.4.7 update lets you opt into four independently reversible improvements in **Settings (F12) → Experimental Features**. Enable an option, then restart the game. Existing gameplay, scoring, tire physics, camera choices and saved progress stay the same.

| Optional setting | What changes |
| --- | --- |
| **Career / Exploration • interactive launch instrument** | A direct aim dial and segmented power meter use the original authoritative controls. Radial exploration retains the real compass heading. Launch remains a separate deliberate action. |
| **Career • compact original launch controls** | Keeps the original sliders and Launch available in smaller desktop layouts. The interactive instrument takes precedence when both options are selected. |
| **Trials • clear-view live telemetry** | Places actual running speed, peak, objective and camera telemetry lower to the side, leaving the central view clearer. The original READY and result controls remain. |
| **Ring Toss • compact loft controls** | Reflows the original loft and power controls at narrow logical sizes while preserving manual shot selection and scoring. |

All four start **OFF**. Your saved OFF selections are respected. To return to the original presentation, turn the relevant option off and restart. Native command-line users can also disable individual options for one session with `-- --no-career-launch-instrument`, `-- --no-career-stock-compact-ready`, `-- --no-trial-run-hud-review` or `-- --no-ring-compact-loft-hud`; a session override does not change saved preferences. Keep the verified public v0.4.6 archive if you want to use that exact older executable. The candidate's actual native and ordinary Web gates must pass before these are offered in a new public version. Dedicated iPad touch and native iOS builds develop separately and are not a desktop release prerequisite.

### Essentials

| Input | Action |
| --- | --- |
| Mouse drag / aim and power sliders | Choose a heading and release speed in Descent. |
| `Space` | Launch / continue. |
| `G` | Earned-tire garage while ready. |
| `C` | Cycle cameras, including human-eye Chase, manual Skate and available creative views. |
| `V` | Watch a recorded highlight in Descent. |
| `R` | Explicitly restart. |
| `Esc` / Main Menu (`F8`) | Pause / choose another game mode. |
| `F10` | Open tutorial / tire lab from Descent. |
| `F11` / `F12` | Fullscreen / persistent quality, camera comfort and optional Film camera preview settings. |

Everest also uses `A`/`D` for heading and `W`/`S` for launch speed. See the [complete player guide](docs/PLAYING.md) for mode-specific details and what the preview includes.

## Where we're going

Tire Chaos is a playable Godot preview, not finished AAA art. The goal is increasingly believable open mountains, cinematic physics comedy and a satisfying, fair progression system. Near-term work includes real GPU and sound acceptance, vegetation pop-in and particle material/scale overhaul, individual source tire surface/detail replacement, denser regional material and asset detail, more polished destruction, more stable collision-coupled tire deformation, and complete geographic Everest mastery. The independent source scenery, individual source tire experiments and optional Close Action camera are not included in this v0.4.7 candidate. Authentic source-scan scenery, connected large-scale geographic terrain, physical tire interaction, projected lens flare, subtle cinematic optics and matched reference-based reviews are independent development priorities. The goal is longer, genuinely playable courses across multiple valleys and modes, not scenery that is detailed only in isolated showcase frames. Expanded challenge content, accessibility polish, replay/video export and optional social modes come later. Current scores and settings are local; no automatic gameplay upload or paid progression is required.

[**See the desktop-first release plan →**](docs/DESKTOP-FIRST-RELEASE-PLAN.md) · [Roadmap and verified feature coverage](ROADMAP.md) · [AAA quality gaps and Godot plugin evaluation](godot/AAA-QUALITY-ROADMAP.md)

---

**Built with** Godot 4.8 · Jolt Physics at 120 Hz · GDScript · Forward+ (native) / WebGL 2 Compatibility (web).

[Player guide](docs/PLAYING.md) · [Engineering & testing](godot/README.md) · [Build/deployment](DEPLOY.md) · [Assets & attribution](godot/assets/ASSET-SOURCES.md) · [License](LICENSE)
