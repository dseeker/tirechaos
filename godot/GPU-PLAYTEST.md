# Irish Meadows desktop GPU playtest

This is a hands-on acceptance protocol, not an assertion that the art is finished.
Use the desktop edition for the visual review; the WebGL Compatibility build
intentionally lacks several Forward+ effects. The rendered landscape, player
controls and physics must work together before judging the first level.

## Run and record

Open `project.godot` in Godot 4.8 Standard and press F5, or launch the desktop
export with its adjacent PCK. Use F1 to visit Irish Meadows in practice mode
without changing earned progress. Use the actual campaign on a new profile for
progression acceptance. Select the Cinematic render profile with F12 and set
the native window or fullscreen resolution (F11).

- Press F7 at any moment in the native game to save the **actual current rendered
  frame** (PNG) and a matching **local GPU report** (JSON) in
  `user://gpu-captures`. The top-left confirmation appears after the screenshot,
  so it is absent from the capture.
- Godot user data is normally under the per-user app-data directory, e.g.
  `%APPDATA%/Godot/app_userdata/Tire Chaos: Reforged/gpu-captures` (Windows,
  actual folder name may be sanitized), `~/.local/share/godot/app_userdata/`
  (Linux) or `~/Library/Application Support/Godot/app_userdata/` (macOS).
  The console reports the precise folder. No files are automatically shared.
- Take captures after at least ten seconds of normal play, especially wide
  landscape, close tire, shadowed wildlife, a real impact orbit and fast roll.
  For GPU timing, take samples at focus/slow-motion transitions and during
  steady rolling. Use separate captures for different render profiles rather
  than changing quality within the same ten-second window.
- Attach the PNG/JSON pairs in chat; they're sufficient for visual/performance
  triage. The report includes renderer, graphics adapter/vendor/API, resolution,
  quality profile, aggregate FPS, p95/p99/worst main-loop frame intervals and
  engine counters. It does not contain account names, machine serials or saves.
  Desktop capture is intentionally disabled headless and on web.

## Acceptance checklist

| Area | Observe in actual game | Reject if |
|---|---|---|
| Terrain | Asymmetric hills, believable ridge/slope, realistic ground at tire level | Repeated sine-wave fins, tiled bands, floating assets |
| Lighting | Surface response to sun and sky, plausible ambient/shadow contrast, contact at feet/tire and stones | Flat ambient, excessive bloom, light leaks or detached shadows |
| Asset fidelity | Credible hollow rubber carcass, tread, weathered stone/wood, realistic wildlife | Untextured primitive geometry or obvious plastic sheen |
| Camera | Legible wide landscape, close subject focus, subtle effects, smooth impact and return | Focus pumping, disorienting clipping, offscreen subject, artificial fringe |
| Physics | Launch left/right and variable power; roll, collide, rebound, exit map if over edge | Invisible walls, forced rails, false score or repeat collision rewards |
| Gameplay | Play a scored run, score/combos, meaningful misses, restart and unlock | Soft-lock, broken retry, menu or persistence |
| Audio | Grounded surface roll, wind and spatial impacts, wildlife calls, volume settings | Missing/looping/stuttering audio or incorrect spatial direction |
| Performance | Compare steady running and impacts on the target GPU | Report persistent stalls/aliasing or visible degradation; no universal FPS claim |
| Web | Same launch and level loop from Pages, keyboard and pointer | Blank or blocked startup, black materials, crash or unplayable frame pacing |

The Python suite validates physics, scoring, camera, persistence and traces.
Actual GPU frame timing and listening tests are separate from headless
assertions. A screenshot from a software renderer is not a GPU benchmark.

## RenderDoc and native frame profiling

The existing F7 PNG/JSON captures record whole-frame latency and renderer settings. For rendering-stage detail use the integrated development launcher:

```sh
python godot/tools/profile_native.py --dry-run
python godot/tools/profile_native.py
python godot/tools/profile_native.py --renderdoc
```

The first command verifies the invocation without starting the game. The second runs Godot Forward+ Vulkan with its built-in `--gpu-profile` output. The third additionally launches under the separately installed RenderDoc command-line tool with Vulkan SPIR-V debug symbols, allowing frame and shader inspection. This is a developer-only path, not a game dependency; do not use profiling captures as unbiased timing results. Requires compatible desktop Vulkan hardware and a locally installed Godot and optionally RenderDoc. On macOS use native Godot Visual Profiler instead of forcing Vulkan when unavailable. No data uploads automatically.

Use [Godot Visual Profiler](https://docs.godotengine.org/en/stable/tutorials/scripting/debug/debugger_panel.html) for CPU rendering and GPU pass times; use the standard Profiler for scripts/physics and the [RenderDoc capture CLI](https://github.com/baldurk/renderdoc/blob/v1.x/renderdoccmd/renderdoccmd.cpp) for frame inspection. Keep resolution, render scale, device, game mode, tire, launch angle, power, camera and trajectory fixed across a before/after pair. Record 60 seconds of uninterrupted normal motion and separately sample impact, vegetation and snowy distance. Use F7 after ten seconds and label both reports. Compare median and p95/p99 frame times, draw calls, primitives, VRAM and GPU pass times; record geometry and visual differences separately. Software Vulkan or GL is a functionality check, not GPU acceptance. Keep browser testing on its own Compatibility profile.
