# Irish whole-map render LOD review — default OFF, no collision changes

Exact base: cce94a031bcca21912381c88ded0ef2821dcfcfd (full combined terrain/ecology/material/camera first-experience source). Flag `--irish-meadow-render-lod-review`, explicit `--no-irish-meadow-render-lod-review`, independent startup-latched OFF. Supports native and Compatibility source, no renderer-specific quality reduction. Actual ordinary exported Web and device GPU qualification remain separate. Only authored Ireland with 2m physical grid and original exact seam bridges; the explicit legacy seam baseline retains original backend. Mapped Ireland, all other biomes, original apron and physical stream policy unchanged.

## Actual geometry and scope

Existing coarse visual terrain sampled every 16m hides narrow real hydrography even though the authoritative 2m physical terrain is correct. The new static visual plan uses 4m across all 54 playable 160m tiles, with 2m in those near actual pond/brook footprints. Pond bounds from actual source sites/radii enclose the maximum irregular shoreline denominator (1.11× actual cutoff1.02), plus 4m pad. River plan samples actual center and water width every 2m along eligible tile x interval. The exact authored derivatives bound center movement by .602m per longitudinal metre; 4m pad safely covers interpolation and neighbouring 4m cells. No fixed coordinates or fake waterways. If the independent rolling hydrology flag is off, all 54 use 4m without new water. Original collision mesh creation, active region selection, body shapes, player forces, scoring, terrain heights, camera and placement untouched.

The base visual meshes are static packed position/normal/UV/tangent/index arrays at actual profile source heights and normals; same grid diagonal as physical collision. Fine physical visuals still replace base meshes exactly through existing stream lifecycle. The original 16m pristine outer apron remains unchanged. Existing RegionalLodSeam uses actual interpolated edge curves and one canonical owner for 2↔4m, 4/2↔16m, and active fine replacements; no seam collisions. No per-frame extra visual tile upload or camera-specific LOD reductions. Native actual startup reports base mesh upload count, total and peak build ms; headless reports planned workload only, not GPU rendering. 10 MB approximate raw vertex/index arrays (exclusive of renderer overhead), no FPS claim.

## Actual standalone exact terrain-source benchmark

Godot 4.8 actual imported Wicklow reference and exact composite terrain/rolling/hydro/starter source, actual ArrayMesh vertices/indices through the new helper; registry/mapped type isolated stubs only (not real game scene or GPU). 54 tiles = 10×2m and 44×4m, 139,574 vertices and 268,800 triangles vs previous 6,534 vertices and 10,800 triangles. Stock equivalent packed mesh build 250ms; new complete map build **plus source vertex verification** 6606ms, peak actual tile build307ms, cloud CPU. This is diagnostic startup work, not a measured native game FPS or physical hardware claim. Zero malformed vertices/indices. Actual mesh interpolation compared with physical 2m collision source at 5,195 real wet sample positions:

| Site | Current stock 16m visible / count | New actual 2m mesh visible / count |
|---|---:|---:|
| Pond 1 | 29 / 117 | 117 / 117 |
| Pond 2 | 42 / 310 | 310 / 310 |
| Pond 3 | 276 / 469 | 469 / 469 |
| Brook | 441 / 4299 | 4299 / 4299 |

Maximum actual mesh vs physical triangle height error <3.8µm due to float32 mesh storage. No geometry claims about water surface shader, reflections or art quality; that independent source lane remains separate.

## Real game qualification

Fresh actual READY stock/positive/explicit negative on the exact combined source. Headless checks actual registered backend and all original physical collision face SHA at six geographic streamer inspection positions; native checks actual all 54 base meshes/triangle winding/source vertices, 5,195 actual wet interpolants, active fine/coarse exclusivity, actual canonical seam strip meshes and existing apron boundary connectors. Deliberate fixed geographic stream inspection is not a natural tire run. Independent comparison requires physical tile IDs/positions/face SHA parity across all arms, exact stock/negative mesh workload and wet visibility, candidate native uploads and measured actual build ms. Also run genuine ordinary career routes, full regression suite, exported Web and actual native rendered screenshots from wet locations before any release; technical water visibility is not photorealistic art acceptance.
