# Localized volumetric snow/rock (v0.6 independent integration)

## Implementation

- Official [Voxel Tools v1.7x](https://github.com/Zylann/godot_voxel/releases/tag/v1.7x), MIT license included as `assets/voxel/VOXEL-TOOLS-LICENSE.md`. Pinned archive 54,457,774 bytes; SHA256 `600737572a5e25541ba6f503e842a3717ba19afafa5474510a6ceff995a1d2d8`. The official native binary is installed with `python3 tools/install_voxel_tools.py`; archive bytes verified before extraction. No Web library is supplied in this release.
- Actual 32³ SDF generated with VoxelBuffer, actual VoxelToolBuffer path subtraction creates a true tunnel, smoother surface through VoxelMesherTransvoxel. Mesh and concave triangle collider use the same normalized geometry and world size. Snow PBR texture maps are the project's existing licensed scans.
- Swiss replaces exactly one existing fixed obstacle (`FixedBoulder_16`, 31 fixed obstacles unchanged) with the editable outcrop at its original placement and radius. This is intentionally local, not replacement of measured elevation terrain and not a universal voxel terrain engine.
- One deferred contact-triggered excavation per outcrop. Real solver impulse, speed and tire mass gates; four bounded directional edit states. Native performs a real VoxelToolBuffer sphere subtraction and Transvoxel remesh. No synthetic points or separate scoring system; the existing rigid collision pathway remains authoritative.
- Browser/no-extension fallback loads five tiny (~190 KiB total) vanilla baked ArrayMeshes produced by the official native mesher, not approximated primitives. Exact native/baked face SHA256 parity for all five states. Explicit Web build excludes native addon; desktop Linux/Windows and macOS package pinned library and license. No browser wasm extension.

## Executed QA (Godot 4.8, cloud Linux)

From `godot/` after import:

```sh
godot --headless --path . --script tests/voxel_outcrop_qa.gd -- --capture-mode --capture-stage=4 --low-quality
godot --headless --path . --script tests/voxel_outcrop_qa.gd -- --capture-mode --capture-stage=4 --low-quality --voxel-fallback
```

Native 15/15; forced fallback 11/11; actual no-extension installed 11/11. Controlled local approach in genuine Swiss game scene (not whole natural mountain run): 20 kg tire, actual measured 12.8712 m/s, 380.958 Ns Jolt normal impulse. 223 of 2,117 initial solid cells removed in sector 2; 3,440 → 3,364 triangles, 1.2374 m deeper physical ray contact. Exact frame/collision region contains true tunnel and solid arch. Ground height unchanged; standard fixed hit count 1. Native/fallback output hash `6d7ba39884d39c7568ad36252acce25066e7d100294410ea5c386bfbc867a626`. Native remesh 20.77 ms, fallback 8.17 ms one run; cloud CPU measurement, not guaranteed target GPU performance. Both export/runtime proof and individual trace are retained externally.

Official Godot 4.8 export templates SHA256 verified (`b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78`); actual native Linux release exported 441,576,612-byte PCK and 10,366,328-byte Voxel Tools release SO. Packaged binary **main scene** launched against isolated synthetic migrated profile that exposes Swiss, no real player data. Actual runtime printed `VOXEL_RUNTIME backend=voxel_tools_native triangles=3440`. Windows/macOS packaging hooks and binary requirements wired; their runtime was not executed in this Linux environment. Web absence-of-extension physics tested, browser wasm export/playtest still pending.

Matched fixed-camera actual Swiss before/after PNG captures (`tests/voxel_outcrop_capture.gd`) executed using 640×360 Mesa llvmpipe native Compatibility rendering; physical light units disabled for that diagnostic render only. Both show same actual object, after a real tire collision. Not a Forward+ GPU performance/photoreal claim.

## Limits and next step

Single local editable chunk, four bounded sectors, one edit per run: the existing game prototype, not continuous snow erosion, not region-scale voxel terrain or an avalanche simulator. No arbitrary excavation, no regrading of surveyed terrain. Player-facing QA should confirm natural approaches, camera clarity, and integration into the eventual Swiss terrain aesthetic. Expand only after actual GPU frame-time and browser export tests; preserve score/hit identity and synchronized mesh/collider.
