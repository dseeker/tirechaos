# Optional genuine photographed Swiss cliff material

Use `--swiss-surface-detail --swiss-genuine-rock` in the native Forward+
experimental Swiss stage. No additional mesh, sampler slots, source download,
physics changes, props, score or Web behavior. The candidate binds the existing
verified [ambientCG Rock045](https://ambientcg.com/view?id=Rock045) actual
surface photogrammetry into the same two texture slots as the previous layered
material. Its source is CC0 1.0, documented 2.4m × 2.4m, Lennart Demes. It is an
artistic regional material analogue, not a photograph of the named Swiss cliff.

The existing archive SHA-256 `424386841e8fbe97879707f82fd370c74a1324a16c4a3b180aff3cee438ffa6d`
and original/derived map hashes in `assets/elevation/dolomite_survey_wall/wall_scans.json`
are independently validated in the review. Existing 1K lossless packed maps:

- sRGB Color + true source displacement alpha: `5856be47cf5591ff3ebe71d35b91cf782e38b035a0b3a2b2084dbb6e20fdb9eb`
- Linear GL normal XY + roughness + AO: `527f38324b97c31aff9c32a1aae89e1eced05448af42d04fae6ad1b2802968ef`

The previous Rock038 provider API recorded height-field photogrammetry, while
its current public asset page classifies it as procedural. This source-method
conflict is explicitly not used as a claim about a real scanned cliff. Rock045
is confirmed by both sources as genuine surface photogrammetry.

The candidate is one coherent exposed cliff treatment: more documented scale
source imagery on steep rock, bounded virtual heightfield relief on the single
dominant triplanar projection near exposed rock (at most seven ray samples,
two existing height fetches per step, fades away from 12 to 36m, virtual depth
strictly capped; this is artistic, not a measured physical displacement),
same true normal/roughness/AO at the displaced UVs, and reduced arbitrary rock
palette desaturation and darkening. No extra texture samplers or polygons.
Existing snow, meadow, light, exposure, fog, terrain DEM and collision remain.
Compatibility/Web and ordinary native defaults still bind the original shader
or original material. A missing candidate resource keeps the existing material.

The independent actual native review uses four localized steep surveyed
physical rock faces and one medium view in both arms, 720×405 actual CPU Vulkan
Forward+ pixels, the same fixed lighting/exposure, same full national 2m and
40m exterior source. Actual mesh/target/physical Jolt evidence confirms geometry
invariance separately. Images and pixel metrics do not establish GPU frame-rate
or photorealistic artistic quality, and no new package/deployment is made.
