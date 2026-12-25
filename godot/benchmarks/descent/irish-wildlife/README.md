# Irish Meadows wildlife polish QA

Run from `godot/` on Godot 4.8/Jolt:

```sh
godot --headless --path . --fixed-fps 120 --script tests/descent_irish_wildlife.gd -- --capture-mode --low-quality --trace=/tmp/irish-wildlife.jsonl
godot --headless --path . --fixed-fps 120 --script tests/descent_wildlife_momentum.gd -- --capture-mode --low-quality --trace=/tmp/irish-momentum.jsonl
python tests/validate_wildlife_momentum.py /tmp/irish-momentum.jsonl
godot --headless --path . --fixed-fps 120 --script tests/descent_audio_mix.gd -- --capture-mode --low-quality
```

The new Irish wildlife test uses the actual Descent scene, existing imported skeletal cow, entire 15-second grazing/idle/walk cycle, slope contact correction and spatial call selection. 13/13 passed: 2956 correction samples, ≤0.008m residual after the joint-space correction, 160 blended simulation ticks, three audible-intent spatial call events. Exact corrected/blended pose replay verified. The 98-assertion mass-transfer/coupled momentum test passed; all five actual collisions, five four-second camera orbits, momentum and articulated bone aggregate invariants passed (see validator). The 30-assertion audio mixer test passed, including 19 real WAV field banks. Headless audio asserts loaded PCM, mixer state and cue dispatch (not speaker audition).

Art remains the original licensed Tevy quadrupeds; no new model claimed. Ambient calls are intentionally sparse and use actual actor locations, with a bounded voice pool independent of the impact channels. Hare/pig/fox/deer use the quiet grassy impact rather than fabricated species-specific distress calls. No physical mass, collider, target scoring, camera, or terrain generation change.

Follow-up genuine bird asset: 8,200-triangle CC0 hooded crow, original 23-bone rig and fly clip, three source maps. Additional tests confirm live imported hand/wing bone animation and exact bird pose restoration from replay. The full dedicated Irish wildlife suite now passes 16/16 (including live flock). This is a new artist-authored source model in place of Irish procedural bird meshes; the existing swept contact envelope and score/escape remain intact. Highland corvids share this model; distinct high alpine raptors retain the procedural feather fallback. See source attribution manifest.
