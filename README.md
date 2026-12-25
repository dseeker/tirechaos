# Tire Chaos: Reforged

**Physics. Mayhem. Tires.**

Tire Chaos is an open-terrain physics game: choose a heading and launch force,
send a hollow tire down a mountain, collect scores and combos from actual
collisions, and watch cinematic impact replays. The Godot edition replaces the
original Babylon.js implementation; the older source remains recoverable from
its archived Git branches and history.

## Play

- **[Browser edition on GitHub Pages](https://dseeker.github.io/tirechaos/)**:
  desktop Chromium/Firefox with WebGL 2 recommended. The Compatibility renderer
  trades some lighting, optics, texture resolution and rendering quality for
  browser accessibility. The initial download is substantial; let it finish.
- **Desktop edition (recommended):** download the Windows x64 or Linux x64 build
  from the latest [GitHub Releases](https://github.com/dseeker/tirechaos/releases)
  or open `godot/project.godot` in Godot 4.8 Standard and press F5. Keep the
  executable next to its PCK. Desktop uses Forward+ and Jolt, with higher
  resolution textures and physical camera optics.

Irish Meadows is the first visual-review level. The six campaign regions,
optional industrial tutorial, 15 earned physical tire classes, 5 post-campaign
mastery powers, 7 Trial modes, Chaos Creator and 5 Avalanche arenas are playable.
Everest uses geographic elevation and contact-triggered snow slabs; see the scope and limitations
in [the detailed roadmap](godot/DESIGN-TRACEABILITY.md). Later regions, broader
campaign content and production-quality art remain in development. Real GPU and
audio acceptance are separate from automated physics tests.

## Controls

Aim and change power with the sliders, or drag and release in the scene. Space
launches; the campaign automatically returns to ready after a three-second result.
G opens the complete earned-tire garage;
C cycles cameras including an orbiting drone; Esc pauses or opens mode navigation,
P pauses, R restarts, V replays a run, Q uses an earned power,
B activates the Rocket boost, T opts into timing challenge. F8 opens mode selection everywhere, F9 campaign, F10 tutorial, F11 fullscreen,
F12 settings. A persistent Main Menu button returns from every mode. Avalanche
keeps its selected camera rather than automatically cutting to every impact.
Career advancement requires distinct physical hits and score; distance and speed
contribute bonuses, not an automatic clear. Everest valley arrival is optional.

On desktop, **F7** saves the actual gameplay image and a local performance report
for feedback. Read the [GPU playtest instructions](godot/GPU-PLAYTEST.md).
No gameplay data is automatically uploaded.

## Development

- [Godot game documentation](godot/README.md)
- [Feature traceability and production roadmap](godot/DESIGN-TRACEABILITY.md)
- [Asset sources and licensing](godot/assets/ASSET-SOURCES.md)
- [Field-audio sources](godot/assets/audio/field/SOURCES.md)
- [Copernicus terrain attribution and notices](godot/assets/elevation/NOTICES.txt)
- [GitHub Pages and export instructions](DEPLOY.md)

Run offline regression tests:
```sh
python3 godot/tests/run_campaign_qa.py --out /tmp/tire-chaos-qa --jobs 2
```
Tests use isolated saves and validate actual game mechanics/JSONL traces, not
discrete-GPU frame rates or human listening. Re-run the browser smoke against the
exported Web build before deploying.
