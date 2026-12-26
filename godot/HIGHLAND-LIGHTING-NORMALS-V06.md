# Highland full-map lighting normal continuity

## Actual forensic evidence

The repeated long stripes were not simply texture tiling or a low near clip. Actual same-camera native Compatibility controls at (1016, 254.993, -650), 640×360: flat lit constant albedo retained the stripes, disabling only terrain cast shadows retained them, disabling seam connectors retained them, changing the near plane from 0.027 to 0.15, 0.40 and 1.0 m retained them, and disabling fog retained them. Uniform **unlit** material removed them; replacing fine visual LODs with coarse representations removed much of the mid-stripe band. The actual regional stream had 243 visible coarse, nine visible fine, 12 seams, zero simultaneous visible coarse/fine for any tile and zero uncovered tiles. Actual camera ray intersections with visible mesh triangle arrays at 49 systematic screen coordinates found five multiple-node intersections (terrain occlusion), none separated by less than 0.5 m, no seam-first and no theoretical 24-bit near-depth collision. The controls support a diffuse lighting/normal LOD continuity cause, not a duplicated terrain collider, z-fight fix, foreground-only screenshot trick, or reason to remove realistic shadows. A prior footprint-filter of coarse normals alone was rejected: the broad far grain improved but prominent stripe boundary persisted.

## Corrected opt-in material

`--highland-light-normal-field` (with the genuine regional terrain and `--regional-landcover-art`) derives a single continuous broad diffuse normal image from the same **actual geometric height posts** used to construct the regional land-cover classification, spanning the complete playable area and scenic apron. The 191 × 171 32m post grid yields a separable centered height gradient footprint, encoded as RGB8; no additional terrain height calls or vertices, physical triangles, target positions, collision or progression changes. Both native and Compatibility shaders sample the same field in world coordinates irrespective of the visual tile LOD. The original source surface normal remains at player close range; blending to the broad terrain lighting normal starts at 22m and reaches full influence at 115m. Color/roughness/near normal maps, actual meshes and material shading remain in use. The single additional small data texture and actual material sampler are enabled through an explicit candidate flag.

## Measured result and reproduction

- Actual full-map gradient QA 6,300 playable samples: mean adjacent source point normal delta 0.12677 → coherent field delta 0.04725; exact physical collision heights unchanged; genuine native/Compatibility shader texture bindings read back the exact generated image. Existing regional material/texture suite re-passed 20/20.
- Two actual native matched upper and mid Highland game camera poses, software llvmpipe Compatibility, 640×360, exact same pristine terrain geometry and primitive counts (226250/226554): repeated thin stripes are substantially removed, leaving actual broader slope shading and near texture intact. Ground region adjacent vertical luminance variation fell from 0.02066 → 0.01289 (upper) and 0.02154 → 0.01018 (mid). Horizontal variation fell 0.00846 → 0.00557 and 0.00779 → 0.00376. These are diagnostic metrics, not objective photoreal scores. The live material reported the 191×171 field bound; actual renderer exited successfully without shader errors (existing cleanup warnings remain).
- The scoped stripe correction is visually accepted, not a claim of final AAA terrain or hardware Forward+ acceptance. Extra shader sampler and hardware image quality still require target GPU review.

```sh
godot --headless --script res://tests/highland_light_normal_field_qa.gd -- --highland-light-normal-field
godot --headless --script res://tests/regional_landcover_art_qa.gd
godot --rendering-method gl_compatibility --script res://tests/highland_stripe_forensics.gd -- --highland-scale --regional-landcover-art --highland-light-normal-field --stripe-field-only --capture-dir=/tmp/highland-field
```

For matched baseline use `regional_horizon_stripe_views.gd` or `highland_stripe_forensics.gd` without the field flag. The diagnostic fixture can visualize controlled near/far/seam/LOD/material/fog variants and logs visible actual mesh ray intersections; it makes no gameplay claim.
