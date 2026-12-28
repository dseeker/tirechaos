# Playing Tire Chaos: Reforged

[Back to the game showcase](../README.md) · [Play in a browser](https://dseeker.github.io/tirechaos/) · [Desktop releases](https://github.com/dseeker/tirechaos/releases)

## Your first run

1. Start Descent. The new career starts in Irish Meadows with a child's bicycle tire and an accessible opening shot. An existing profile can start later.
2. Adjust heading and launch speed with the sliders, or drag in the scene and release. A short directional indicator shows your chosen heading, not a predicted route. Press **Space** to launch using the current sliders.
3. You cannot ordinarily steer the tire after releasing it. Ground shape, grip and collisions determine the route. Earn points by hitting distinct obstacles, chaining impacts and collecting skill bonuses.
4. Let the tire roll, tumble, collide and score until it genuinely comes to rest. There is no timed finish or valley finish line; crossing the valley is just an optional milestone. Leaving the actual playable mountain fails the throw, even if you reached the score goal. After rest or a map exit, wait three seconds to return to READY. The next tire does not launch on its own. Inspect/replay the result to hold it. A new stage becomes available after its score **and** unique-hit goals are met with a genuine resting finish.
5. Your stage's targets and earned points carry over between shots. Running out of five attempts opens a new volley instead of deleting the stage's score; spent powers do not recharge from volley refill. Explicitly restarting the stage resets its active score/targets. Earned records survive in the local profile.

## Controls

| Input | Descent action |
| --- | --- |
| Aim/power sliders or mouse drag and release | Set heading across 360° and launch speed. |
| Space | Launch or continue a result. |
| `G` | Garage in READY; inspect earned tires and available stages/modes. |
| `C` | Cycle camera; inspect a result (cancels auto-return). The v0.4.3 preview starts ordinary runs in low Skate and retains human-eye Chase and available creative views. |
| `P` | Pause a running Descent or hold its result. |
| `V` | Highlight replay (cancels auto-return). This is in-game playback, not exported video. |
| `R` | Restart the current stage with a fresh stage score/targets. |
| `T` | Opt into timing challenge when ready. |
| `Q` | Activate an equipped, earned ability where supported. |
| `B` | Rocket boost when the earned Rocket variant is equipped and airborne (`Q` also activates it). |
| `F1`–`F6` | Enter unlocked-stage practice (career progress is not awarded). |
| `F9` | Return to the first mountain in career. |
| `F10` | Open the separate tutorial / tire lab. |
| `L` / `M` | Toggle lens effects / Foley in Descent. |
| Esc / Main Menu / `F8` | Universal pause / mode selection. Close any open Garage, Atlas or Settings overlay first. |
| `F12` | Persistent settings: quality, sound and camera comfort, plus optional Film camera preview (off by default). |
| `F11` | Toggle fullscreen in Descent on desktop. |
| `F7` | Save a native gameplay screenshot and local performance report. |

Other modes have on-screen instructions. Everest's geographic stage has visible earned-tire selection, direction and power sliders and the same orange Launch button. Use the mouse or `A`/`D` for direction, `W`/`S` for speed, Space to release, `C` for camera, `R` to reset the stage and `G` or Garage to return to the career garage. The golden direction indicator shows the chosen heading, not a predicted route. Avalanche keeps its selected camera instead of cutting on each impact.

## Career stages & rewards

| Stage | Score goal | Unique physical hits |
| --- | ---: | ---: |
| Irish Meadows | 1,100 | 3 |
| Highland Run | 1,750 | 4 |
| Dolomite Descent | 2,500 | 5 |
| Caldera Run | 3,000 | 6 |
| Swiss Alps | 3,400 | 7 |
| Everest | 4,000 | 8 |

A successful result earns a star rating based on score and the stage's skill objective. Two stars in each clean stage unlock Mastery and the monster truck. Three legendary heavy tire classes require further mastery medals and accomplishments. Practice does not unlock career records, and clean career never uses powers. An off-map failure cannot satisfy a stage's completion gate even if it has banked points. A ten-hit challenge is optional, not the minimum for all mountains.

## Getting the best picture

- Desktop Forward+ is the recommended visual experience. The browser version uses WebGL 2 Compatibility and lower-cost rendering while retaining the gameplay rules.
- Use **F12** to choose Performance, Balanced or Cinematic; these profiles change native rendering resolution and quality. Independent volume and lens/comfort controls also save locally.
- In the v0.4.3 preview, enable **Film camera · preview** in Settings if desired. Desktop Forward+ native High/Ultra can apply restrained grade, selective physical focus/DOF and actual bounded motion-vector blur. Web Compatibility offers reduced grade only, no physical DOF or motion blur. The Film preference alone does not turn on the Web scene lens overlay: press `L` to enable it if required. Lens strength, reduced-motion and quality settings continue to apply.
- The garage uses a fixed human-eye mount and actual tire dimensions. A tiny child bicycle tire appears much smaller than a mining tire; thumbnails have separate readable display framing.
- For useful feedback on your own GPU, press **F7** after normal play to save a real rendered PNG and a matching report. [Desktop GPU playtest and report directions](../godot/GPU-PLAYTEST.md) explain where those files go. Nothing is automatically uploaded.

## Preview limitations

The game is in development. The six campaign regions and the modes are playable prototypes, not finished photoreal environments. True-scale Everest currently has partial mastery support; select no equip when prompted. The tire's detailed visible deformation is driven by actual contact, but the main career's collision proxy is rigid, not a fully compliant simulated rubber carcass. Local replay does not yet export video. Browser/mobile device coverage, frame pacing on GPUs, audio acceptance and stage-wide balance across the 15 tire sizes still require review. Read the [roadmap](../ROADMAP.md) for planned features and the [engineering notes](../godot/README.md) for the actual test evidence.
