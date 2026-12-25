# Player settings pass

Two actual suites: 30 Foley checks and 21 new settings checks, plus audio trace validator, no failures. Isolated profile verifies default values; modal pause/continue; real engine bus volume and mute for independent impact, rolling and ambience; versioned persistence, malformed values, restore defaults and pause restoration. The separate native UI-only capture verifies all three actual viewport scaling/MSAA profiles (60% disabled, 80% 2x, 100% 4x) and shows the settings overlay, not a gameplay scene. Rendered with software Vulkan Forward+; not a GPU performance benchmark or audible playback test. Lens and motion values are persisted now, with visual application supplied by the parallel cinematic optics workstream.

Run:
- `python tests/run_campaign_qa.py --out /tmp/qa-settings --only player_settings audio_mix --jobs 2`
- `godot --path . --script tests/player_settings_view.gd` (native)
