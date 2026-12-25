# Tire Chaos agent development guide

The primary project is `godot/project.godot`, Godot 4.8 Standard, GDScript,
Jolt physics, Forward+ on desktop and a separate single-threaded WebGL 2
Compatibility export. The legacy Babylon.js game is archived in Git history.

## Product invariants

- Open downhill terrain, no arbitrary side barriers or fixed racetrack;
  free heading and launch power, natural deflection and off-map run failure.
- Six distinct regions from Irish Meadows to Everest and industrial tutorial;
  four distinct shallow Swiss ponds with continued downhill motion.
- Ten earned hollow tires, five earned consumable powers, score/combos tied to
  actual physical events. Never award score from fabricated fixture hits.
- Wildlife collisions transfer actual momentum using tire/animal mass and
  preserve non-graphic articulated recovery.
- Four-second real-time cinematic orbit, physical wide/detail lenses and
  replay; HUD and camera do not change game physics.
- All seven Trial modes, Chaos Creator and physical Avalanche arenas.
- Single-player offline by default; local data is not silently uploaded.

See `godot/DESIGN-TRACEABILITY.md` before changing scope. Keep source asset
licenses/manifests, correct units/mass/geometry, reproducible tests, and an
honest distinction between functional prototype and production art. No paid
assets or unlicensed content without authorization.

## Verification

Run the relevant script in `godot/tests/` and complete integrated suite
(`python3 godot/tests/run_campaign_qa.py --out /tmp/tc-qa --jobs 2`).
Use fresh output directories to avoid mixing logs or player saves. Add actual
trace validators for physical events. Visual tests must inspect real game
frames, not generated concept art. Software renderer frames do not establish
gaming GPU performance. Native F7 captures are local and user-triggered.

Web export is built from a separate staging copy. Keep desktop texture,
camera, and renderer quality unchanged by browser optimization. Verify
the resulting WASM in Chromium against the same entry point as Pages. Do not
commit generated exports, .godot caches, QA saves or downloaded engine binaries.
