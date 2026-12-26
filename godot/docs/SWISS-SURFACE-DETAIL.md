# Swiss photographic micro/macro surface detail pilot

The actual matched orthophoto review showed improved valley land cover but a smooth, highly averaged snowfield and uniform gray cliffs near the tire. The native shader projected rock color in three axes, but roughness in XZ only; the two rotated albedo samples did not share the matching normal/roughness projection. The base snow used a 4m repeat of a 2m physical photoscan. All normal perturbation faded by 210m, and the distant albedo became nearly flat scan averages. Residual meadow could also remain visually between rock and powder high above the intended snowline.

## Existing, verified source materials

No new downloads or fabricated geometry. The candidate adds existing [Poly Haven Snow 03](https://polyhaven.com/a/snow_03) weathered-snow color, GL normal and roughness (2K CC0), and existing [ambientCG Rock038](https://ambientcg.com/view?id=Rock038) packed 1K height-field photogrammetry color/height and RG GL normal / B roughness / A ambient occlusion (CC0), documented in `assets/elevation/dolomite_survey_wall/wall_scans.json`. These are realistic material analogues, not geographic Swiss cliff scan locations. [Snow 02](https://polyhaven.com/a/snow_02) and Snow 03 are both actual 2m-wide material scans; [Marble Cliff 03](https://polyhaven.com/a/marble_cliff_03) is 5.7m wide. Rock038's source scale is unspecified: the shader's 4.5m repeat is an artistic scale analogue.

Actual source inspection in Godot 4.8 (8-texel stride):

| Source map measurement | p10 | p90 |
|---|---:|---:|
| Clean Snow02 normal XY magnitude (p90) | — | 0.508 |
| Weathered Snow03 normal XY magnitude (p90) | — | 0.837 |
| Marble Cliff 03 normal XY magnitude (p90) | — | 0.756 |
| Layered Rock038 normal XY magnitude (p90) | — | 0.898 |
| Rock038 source height alpha | 0.337 | 0.855 |
| Rock038 source roughness | 0.573 | 0.792 |
| Snow02 roughness | 0.788 | 0.820 |
| Snow03 roughness | 0.835 | 1.000 |

The distinct actual source channels support separating clean powder, weathered thaw/scree margins, and layered exposed stone instead of relying on the same scan everywhere. A single-projection analytic illustration at measured powder normal p90 changes the reference angle from 11.2° (old attenuated XY) to 21.0° (candidate reconstructed slope), **not a rendered normal/pixel**. At a hypothetical mixed snow/stone contact the measured normalized scan alpha p10/p90 moves exposed rock weight approximately −0.049/+0.107 while preserving total cover.

## Material-only candidate

With explicit `--swiss-surface-detail` on native Forward+:

- Signed, right-handed triplanar projections apply matching source normal and roughness coordinates, including inverse secondary texture rotation. Recover normal Z / bounded slope from GL XY, blend in world tangent plane and use mip gradients plus distance falloff.
- Correct the powder and marble source repeat dimensions. Blend the genuine weathered-snow scan only around mixed thaw/scree margins, not across the clean high snowfield. Transfer residual high-altitude meadow into snow/rock using actual altitude and surface orientation.
- The second genuine layered rock scan provides distinct crevices, normal, roughness and subtle source AO. Its *normalized source height* only changes the local paint boundary so protruding features reveal rock and depressions retain snow; clamp weight changes and preserve cover. No vertex or collider displacement.
- A bounded, low-frequency reflectance ratio sampled from the actual layered scan carries mid-distance cliff variation without artificially enlarging geometric bumps or adding saturation. Existing photographed macro color remains, as do the ordinary terrain art palette and fog/light calibration.
- The shader samples actual roughness and restrained dielectric specular instead of forcing uniform rock detail. Ambient occlusion is source-derived and direct light remains authoritative.

The new shader is dynamically selected only when requested. The original native shader (11 declared texture samplers) and original Web/Compatibility shader (8) remain byte-identical and are not replaced or given extra maps. The candidate declares 16 texture samplers with source-dependent branches and distance-filtered relief, so target desktop GPU cost must be measured before default promotion. Native GL is intentionally not used as a disguised Forward+ screenshot. Optional Terrain3D visual plugin material is independent: this candidate applies to the actual existing SwissTerrain mesh material, not the plugin's own shader.

## Verification and visual gate

`tests/swiss_surface_detail_qa.gd` runs in real Godot headless, imports the actual maps and checks candidate selection, base material retention, source path/dimensions/mipmaps, all existing source channels, Godot shader resource uniform parsing and Web/ordinary shader isolation. Actual isolated resource QA passed 41 assertions with no failures. This proves source bindings and data, **not** shader GPU draw, image quality, actual FPS, terrain geometry or browser rendering.

For a matched real-native review on the same tested commit, settings, physical geometry and source photographs:

```bash
godot --path godot --rendering-method forward_plus --resolution 1280x720 --script tests/swiss_surface_detail_views.gd -- --swiss-survey-detail --swiss-photo-macro --capture-dir=/tmp/swiss-material-before
godot --path godot --rendering-method forward_plus --resolution 1280x720 --script tests/swiss_surface_detail_views.gd -- --swiss-survey-detail --swiss-photo-macro --swiss-surface-detail --capture-dir=/tmp/swiss-material-after
```

Actual Swiss stage fixture includes the five previous real survey comparison sites, freezes the real tire, explicitly sets the physical camera lens (not overridden Camera3D FOV), uses matched source positions, lets the HDR/temporal rendering settle, saves real framebuffer PNGs and a manifest. It refuses headless or Compatibility rendering. Keep any surveyed geometry candidate flags identical on each side.

Visual acceptance: distinct snow/rock margins and exposed natural fractures up close, detailed but not oversized powder grains, plausible horizontal/vertical reflectance, no obvious tiled macro material, no glitter/flicker while moving, retained valley orthophoto and unchanged physical snow behavior. Actual target Forward+ shader draw, matched native frame review, real gameplay physics gates and browser build/playtest remain pending.
