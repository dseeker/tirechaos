# Matched standalone lighting and real quality budget

The campaign lighting improvements previously did not reach independent Bowling, Curling, Dizzy Derby, Ring Toss, Tire Golf, Avalanche Artist, Speed Demon or Chaos Creator. All eight real production lighting entry points now register their actual native environment effect state and honor the four desktop graphics tiers. The existing High/Ultra visual baseline remains unchanged unless the explicit daylight candidate is requested.

## Measured HDR source mismatch

The six outdoor standalone modes use the same bundled photographic `table_mountain_1_puresky.hdr`. A Godot 4.8 `Image` decode of the real RGBE source measured:

| Source measurement | Actual value |
|---|---:|
| Image size | 1,024 × 512 |
| Peak RGB component | 65,408 |
| Brightest source azimuth | 229.394531° |
| Brightest source elevation | 12.832031° |
| Upper hemisphere weighted mean luminance (relative) | 0.821756654 |
| With existing 2.8 cubemap-only solar limit | 0.238737089 |
| Fraction of weighted source integral limited | 70.94796% |
| Upper-hemisphere texels above threshold | 513 of 262,144 |

The actual old direction from the Godot `DirectionalLight3D` basis was **310° azimuth / 42° elevation** in the five outdoor Trials and **305° / 44°** in Creator, mismatching the clearly visible photographed sun by roughly 76–81° in azimuth and 29–31° in elevation. The explicit `--standalone-daylight-lighting` Forward+ candidate aligns the real directional sun to the exact source position. Bowling and Curling are indoor-style arenas with no photographic sky; their authored key direction remains unchanged.

For the three downhill-course modes (Speed, Derby, Golf), the authored `trials_sky.gdshader` already caps only the irradiance cubemap's brightest region and retains the horizon fill, so the exact sky material/parameters remain in use. In Ring, Artist and Creator, the raw panorama is replaced with the existing campaign `outdoor_sky.gdshader` using the **same photograph**; the visible sky remains controlled separately from the capped cubemap contribution. The source guard refuses to use this specific solar direction with an unmatched future sky texture.

This is source-based alignment, not an absolute photometer: the RGBE values are relative. Do not infer the on-screen light balance from the source integral alone. The real Godot physical camera aperture/shutter/ISO, direct lux and temperature, authored sky energy and original 30,000-nit background scale are not modified. No extra fake sun, filters, terrain, collision, launch power, animation or score changes are made.

## Native graphics budget

| Tier | Authored SSAO | Authored SSIL | Authored near volume | Authored glow |
|---|---|---|---|---|
| Performance | Suspended | Suspended | Suspended | Preserved |
| Balanced | Preserved | Suspended | Suspended | Preserved |
| High/Ultra | Preserved | Preserved | Preserved | Preserved |

Glow preserves Bowling/Curling's existing arena accents at every tier; an unauthored effect is never forced on. The source resource state can be checked even in headless Godot without claiming a render. All original numerical effect, sky, camera and light parameters remain invariant during quality changes.

The explicit candidate also registers each mode's sun with the existing live four-split blended native shadow presets. The original maximum shadow reach caps each stage: 45m indoor, 110m Advanced Trials, 120m Creator. Contact shadows remain opt-in for High/Ultra. Without the candidate flag the original shadow state remains unchanged. F7 now includes actual mode, HDR alignment, current/author-authored effects, sky values and sun direction. Native GL, WebGL and nonphysical project settings receive none of these desktop changes.

## Gates

Run the actual lighting-only source fixture twice (all eight production entry points; no arena build or gameplay mutation):

```bash
godot --headless --path godot --script tests/standalone_lighting_qa.gd
godot --headless --path godot --script tests/standalone_lighting_qa.gd -- --standalone-daylight-lighting
```

Actual Godot light/resource QA: baseline 238 assertions, candidate 256 assertions, all passed against the current source overlay. These verify the actual camera, sky, live effects, directional basis, source bytes and F7 resource reports, not a rendered frame or FPS.

For native visual review, use matched exact-source actual game screen captures from the existing `tests/ux_screen_inventory.gd` with the same resolution/quality and isolated fresh settings/saves. Example, replace `$SHA` with the tested commit, and select the real inventory case (`bowling`, `curling`, `dizzy`, `ring`, `golf`, `artist`, `speed`, `creator`):

```bash
godot --path godot --rendering-method forward_plus --resolution 1280x720 --script tests/ux_screen_inventory.gd -- --inventory-case=golf --inventory-phase=ready --inventory-source="$SHA" --capture-dir=/tmp/golf-baseline
godot --path godot --rendering-method forward_plus --resolution 1280x720 --script tests/ux_screen_inventory.gd -- --inventory-case=golf --inventory-phase=ready --inventory-source="$SHA" --capture-dir=/tmp/golf-candidate --standalone-daylight-lighting
```

The native screenshots must be checked for readable fairway and target shadows, authentic HDR horizon, bright accent/color fidelity, tire contact and shadow stability during actual motion. Actual GPU timing and browser regression remain necessary before promoting the solar/shadow candidate.

Engine reference: [Godot physical light/camera units](https://docs.godotengine.org/en/4.8/tutorials/3d/physical_light_and_camera_units.html), [Environment property semantics](https://docs.godotengine.org/en/4.8/classes/class_environment.html), [renderer differences](https://docs.godotengine.org/en/4.8/tutorials/rendering/renderers.html).
