# Kilauea cooled crust and atmospheric impostor refinement

Native opt-in `--kilauea-crust-refinement` requires `--kilauea-lava-surface` on actual surveyed Kilauea. Prior actual review 51969225609 had 44–47% near-ground pixels under luma32, broad pulsing orange islands and a clipped white plume. Photo comparison to USGS HVO June2023 crust/lobe imagery and December2024 wide field found deficiencies. This iteration changes visual source only, not the measured LiDAR, heat/hazard SDF, scoring, tire or collision.

**Crust:** existing credited Dark Rock scan median .0114 linear; art-calibrated bounded charcoal/silver-gray fresh crust reflectance and dielectric roughness/specular, irregular warped plate boundaries, narrow intermittent hot seams, actual texture contrast, analytic shading-only 7.5cm crest normal slope with pixel-footprint fade, lower emissions on steep basin slopes (still visible authored hazards). No new samplers. Not measured Kilauea BRDF or geometry.

**Plume:** actual native unshaded billboard output clipped white at 7200 multiplier; normalized to 1 only in this explicit candidate, preserving actual illuminated physical FogVolumes and stage sun, camera exposure, environment, Web/Compatibility. Compare actual GPU-style renderer via CPU Vulkan software only.

Same six matched poses and heat phases, exact source/hash and physical source. Validator requires same lighting except the explicit billboard normalization and candidate field; actual PNG hashes, real draw counts, clipping/highlight and luma diagnostics. Artifact-only dedicated branch, no deploy. See prior reference links in KILAUEA-LAVA-HOSTED-REVIEW.md; photographs separate, public domain.
