# Material-shaped discrete impact chips

Independent source-only appearance review on public v0.4.3 / 6ec0c924. Default-off `--material-shaped-impact-debris-review`; explicit `--no-material-shaped-impact-debris-review` wins (including when both supplied). No new asset downloads, plugins, gameplay scripts, forces, scores, target colliders or fragment body changes. Existing discrete chips are retained visibly rather than removed.

## Specific dated-looking resources

- Compact career `ImpactSpectacle.configure` has 30–90 identical opaque BoxMesh chips (low-cost cap32), wood .12×.018×.044m, generic nonwood .075×.055×.05m. The uniform warmed and lightened dust tint can make rectangular wood pieces look like gold bars.
- `TireTerrainFX.rock_hit` has 28–72 hard-contact rubber flecks (low cap30), black rectangular BoxMesh .058×.012×.024m scaled by tire radius. These are separate from ordinary rolling dust, which is already one soft quad with zero solid rolling clumps.
- Larger physical crate fragments remain separately real Jolt bodies. This candidate intentionally does not alter their collider shape, mass or finite momentum. Existing non-Irish legacy crate geometric boards and low-poly stone pieces are a separate future physical/visual review.
- Swiss/Everest geographic target contact event handlers currently score/foley/retire (Everest also cinematic) but do not use ImpactSpectacle. A separate event-only appearance integration after actual geographic solver contact and render evidence is needed; not bundled here, and do not visually fake a whole-body durable prop fracture.

## Actual resource change

Three deterministic asymmetric closed ArrayMesh variants per wood/metal/stone/rubber/ice role, two surfaces (weathered exterior and darker/matte cut edges), 20 triangles each, explicit outward normals, length-aligned wood grain UV, tangent-space normal map tangents, no emission. Tapered and curled skinny wood/rubber/metal chips, thicker irregular stone/ice. Base local dimensions (metres) wood .126×.021×.045; steel .104×.012×.057; stone .083×.059×.067; rubber .064×.015×.029; ice .084×.046×.054. Actual asymmetric bounds fit these small envelopes with bounded variation; burst chip scale .70–1.65 by tire radius, rubber original .65–2.3 radius scale. These are distinct deterministic authored chip silhouettes, not photographed object scans or giant block fragments.

Actual compact impact uses the wood/metal/stone roles; actual hard-rock effect uses rubber; ice resource validated for later geographic material mapping, not currently wired to ice events. Lazy PBR loading/cache only when variant material is actually requested. Existing CPU particles remain the backend, split exact count across 2 low/3 native mesh emitters. Existing overall particle count, lifetimes, trajectory, gravity, dust/streak settings and 4-impact burst cap unchanged. The rock material variants are one group node per event under the existing 3-event cap; existing original fine dust remains a single soft billboard. Candidate adds a limited number of render-only mesh triangles/nodes; real GPU/Web performance and appearance still need A/B. No new physical body or contact trigger.

Source textures already in game and documented in assets/ASSET-SOURCES.md:
- Wood: [Poly Haven Weathered Planks](https://polyhaven.com/a/weathered_planks), verified 2K CC0 albedo/GL normal/roughness. Length-aligned grain, dark matte exterior.
- Steel: [Barrel 03](https://polyhaven.com/a/barrel_03), CC0 existing albedo/normal/packed ARM; subdued matte cut face and restrained metallic.
- Stone: [Rock Ground](https://polyhaven.com/a/rock_ground), CC0 existing albedo/normal/roughness.
- Rubber: [Old Tyre](https://polyhaven.com/a/old_tyre), CC0 existing reprojected scan derivatives; small crown texture crop, no full sidewall label.
- Ice: existing regional glacial ice color/normal/rough maps, credited ambientCG CC0 [Ice002](https://ambientcg.com/view?id=Ice002) procedural cracked ice (not a scan).
- Primary Godot established workflow [SurfaceTool](https://docs.godotengine.org/en/4.8/classes/class_surfacetool.html), [procedural geometry](https://docs.godotengine.org/en/4.8/tutorials/3d/procedural_geometry/surfacetool.html), [particle shader/CPU simulation distinction](https://docs.godotengine.org/en/4.8/tutorials/shaders/shader_reference/particle_shader.html).

As an **albedo source-pixel proxy, not a render**, local Pillow sampled existing RGB textures × authored material channel tint (rubber crown crop), no lighting/normal/metallic shader. Mean tinted RGB: wood (.225,.177,.135), cut wood (.275,.214,.165), metal (.193,.239,.288), stone (.366,.336,.288), rubber (.061,.055,.049), ice (.314,.424,.396). Simple high brightness warm-color proxy (R>.58,G>.40,B<.30) no matching pixels for wood/cut/metal/rubber/ice; stone ~2.4e-7 fraction. This avoids uniform bright golden bars in source albedo; actual lighting and shape silhouette still require rendered evidence.

## Actual lightweight resource QA

Godot 4.8 headless actual Mesh/material/particle resource construction, not a world launch or GPU render. For all five roles ×3 variants: verify watertight topology (each undirected triangle edge shared exactly twice), nonzero volume, 20 triangles, finite vertices/unit normals/tangents/UVs, valid PBR maps/no emission, small bounds, unique silhouettes, cached same resource. Actual ImpactSpectacle recipe fixture creates actual CPU particles and verifies original count/dust/streak/ballistic settings; actual hard-contact rubber group resource fixture checks exact count, group/event-cap resource and unchanged continuous dust. Exact default/negative remain legacy box mesh resources and original hard-contact profile, no activated backend. Resource fixture is not literal player collision or renderer proof.

Run from godot/:
- `godot --headless --path . --script tests/material_shaped_impact_debris_resources_qa.gd -- --material-shaped-impact-debris-review`
- Repeat both positive and `--no-material-shaped-impact-debris-review`; repeat unflagged.

Observed final active76/76, explicit negative65/65, unflagged65/65; clean script logs. Next validation: matched native Forward+ and Compatibility Web actual close skate camera rock contact plus ordinary crate solver impact, same scene/tire/input/contact frame/time exposure, before and after frames/short footage, actual visible material shape and shadow/performance. Existing large finite physical crate pieces remain unchanged and require their own geometry/mass/hull proof if upgraded. Do not assume photorealism from headless resource/albedo checks.
