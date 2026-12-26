# Actual screen inventory / UX-01

This capture-only fixture records the actual Godot scene and its live user controls. It does not construct duplicate mockups, change gameplay, fake results, unlock real player progress, or save into a user's existing profile. Run in an isolated `XDG_DATA_HOME` and use `--capture-mode` so career is read-only. Source SHA must be the exact gameplay tree under capture; verify the capture commit differs from gameplay only by this harness/tool/docs. `--inventory-harness` may record the exact fixture revision as a runtime argument. Renderer, physical-light-units setting, native viewport size, actual scene, observed state, fixture context, SHA256 and per-screen proof are included. An incomplete result records a gap, never a fake screenshot.

## Bounded capture per mode (one process at a time)

```sh
godot --path godot --rendering-method gl_compatibility --resolution 1280x720 --fixed-fps 60 \
  --audio-driver Dummy --script res://tests/ux_screen_inventory.gd -- \
  --capture-mode --inventory-case=bowling --inventory-phase=all \
  --inventory-source=<exact-40-character-gameplay-SHA> --capture-dir=/path/bowling
```

`ready` captures initial ready/manual aim (when integrated) plus actual pause; `all` continues with explicit legal launch, actual moving screenshot, pause and natural one-attempt results/editor return, up to 10,000 physics ticks by default. Increase `--inventory-max-ticks` deliberately for huge maps; timeout is an observed coverage gap. No forced stop, injected points or fake result. Normal controls via actual pointer events where possible. Captures are actual local sessions; a low-power failed result is still a valid result screen, not proof of game completion.

- `hub`: real mode launcher top/bottom with all 12 navigable entries, actual pause and settings (from actual loaded Bowling scene, no interactive previews).
- `garage`: actual campaign garage fresh collection, locked style/fitting inspection, real studio view, explicitly read-only all-15 entitlement demonstration, giant elite/fitting controls and live stage selector. In the entitlement demo prior medals are seeded **only** to expose real available controls, not claimed as earned play. Scrolls real controls; if a control is off-screen/inaccessible it is a gap and should prompt UX correction, not hidden.
- `descent`, `avalanche`, `bowling`, `curling`, `creator`, `tutorial`, `dizzy`, `ring`, `golf`, `artist`, `speed`, `explore`: actual 12 mode scenes. Creator result is its real editor return; Explore includes the actual launch-coordinate map. Ring loft and timing aim/power are real UI controls. Record actual observed ready/running/result/pause for each.
- `hud-standalone` is deliberately not a replacement for a minigame. The actual `golf_timing_hud_qa.gd` separately captures its isolated Control on request; such fixtures do not satisfy the game screen checklist.

## Contact sheets and inventory

```sh
python godot/tools/build_ux_inventory.py /path/garage /path/bowling /path/ring \
  --source-sha <same-exact-gameplay-SHA> --out /path/contact-sheets
```

Produces `screen-index.csv`, `coverage.json`, per-mode labeled pages and overview contact sheets. The builder verifies every native PNG SHA/dimension and rejects mixed source snapshots, duplicate different screenshots or missing images. The derivative contact sheets are reduced native readbacks, not generated concept art. `--strict` fails incomplete coverage. Preserve original PNGs/manifests as evidence, label rendering method; software Compatibility/Forward+ is not real GPU proof. Coverage is 12 real modes plus hub/garage/settings, not a claim that all six campaign stages, all career variants, every level, platform or accessibility view are captured. Expand board sets with honest state/renderer provenance.
