# Optional Swiss village craft pass

The matched five-view Swiss orthophoto review showed improved geographical
color, especially in the valley. The authored chalet/church silhouettes
still look repetitive: dark one-layer roof surfaces, flat window grids,
little change between formal gables and utility sides. This is a focused
desktop-first experiment to make the existing structures read as buildings,
not a new mapped village or a photo-real quality claim.

Enable with `--swiss-village-craft` (it also enables the existing residential
facade material profiles when used alone). It is **not** a default flag
in world preview or production. An explicit `--no-swiss-village-craft`
overrides it through the existing WorldPreviewProfile mechanism.

- Four deterministic tint/cladding families retain the real imported
  scanned maps but use less dark roof tints, warm/cool variation and more
  natural plaster/stone contrasts. A low stone rain-splash plinth sits
  inside the original plaster wall volume.
- The existing roof remains the exact original silhouette and rise:
  small underside soffits, fascia and rake beams represent the structural
  overhang. Native close detail adds regularly spaced visible rafters
  underneath; the browser skips this extra geometry.
- Native window geometry uses an actual dark reveal, separate physically
  recessed glass plane, perimeter sash rails, mullions, stone sill, and
  shallow louver detail on applicable shutters. The three muted glass
  colors vary between window positions without RNG or gameplay effects.
  Existing gable/side apertures are retained; suitable low side windows
  have smaller utility proportions, breaking the repeated clone grid.
- Web keeps the original close-detail triangle counts and cutoff, using
  the new base roof/plinth/material variation only and existing simpler
  window meshes. Desktop detail remains in the existing 240 m visibility
  batch. No added dynamic lights, materials downloaded at runtime,
  transparent glass sorting, or shadow passes.
- No changes to SwissLandmarks layout, generated foundation records,
  target IDs, terrain, collision recipes, scoring, player save or other
  stage architecture. Dolomite calls the existing configure method only,
  which is unchanged. No new external assets; all five actual textured
  roles use the previously imported CC0 maps listed in
  [alpine architecture provenance](../assets/terrain/alpine_architecture/SOURCES.json)
  and [village siding provenance](../assets/terrain/swiss_village_realist/SOURCES.json).

## Verification

Run the direct generated mesh/material fixture:

`godot --headless --path godot --script tests/swiss_village_craft_mesh_qa.gd`

The initial Godot 4.8 headless witness used the real candidate architecture
script dynamically loaded in the imported game context (only duplicate
global class registration removed before merge). It passed 29/29.
Four deterministic house profiles at scales 0.8, 1.0, 1.15, 1.3 and a
1.25-scale church had exactly unchanged original wall/roof collider
recipes, no added collision nodes, finite actual vertices/normals/tangents,
and decorative bounds within 10 cm of the previous visual bounds.
Actual maximal frame vs glazing outer depth difference was 7.3 cm.

| Fixture | Prior base triangles | Crafted base | Prior close detail | Crafted native close | Crafted web close |
|---|---:|---:|---:|---:|---:|
| House A | 126 | 202 | 1584 | 2616 | 1584 |
| House B | 126 | 214 | 1512 | 3312 | 1512 |
| House C | 126 | 202 | 1896 | 3696 | 1896 |
| House D | 126 | 214 | 1632 | 3432 | 1632 |
| Church | 130 | 218 | 1608 | 2832 | 1608 |

All five actual scanned material roles retained diffuse, GL-normal and
roughness texture channels. Native peak close detail 3696 triangles and
11 surfaces, original Web close triangles preserved; extra base 76–88
triangles only. This is not a measured frame-rate improvement. The actual
full-stage matched before/after visual review, browser budget verification
and integrated career proof are still required before promotion.
