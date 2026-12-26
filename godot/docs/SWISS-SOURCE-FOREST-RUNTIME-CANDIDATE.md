# Swiss source forest runtime candidate (unvalidated integration)

Actual source atlas CPU bake is complete and verified; see
[Swiss source bake evidence](SWISS-SOURCE-FOREST-BAKE-EVIDENCE.md).
The attached runtime source is a connector-only candidate written after
the agent environment became read-only. **No Godot parser, import, native
render, full terrain run or regression test was run against this source
candidate.** Existing game defaults are untouched; don't promote before
importing and checking it in a writable or hosted project.

Enable explicitly with game user arg `--swiss-forest-lookdev`
(`--no-swiss-forest-lookdev` disables). Desktop only. Existing source Norway
spruce and Scots pine models retain authentic LOD1/2 source polygons,
vertex colors, UV, PBR maps. Normalized rooted species palette uses actual
measured wood base and exact site height. Near, mid and far use one
metric site pose; previous physical radius/height and actual matching
trunk visuals unchanged. No new or altered tree/target/building sites.
Existing woodland stand assignment is deterministic by actual elevation,
terrain aspect and stable spatial cell, not a random camera/tire-driven
choice. Existing woodland density preserved; visual canopy footprints
slightly wider and continuous, no added nonphysical trees.

The opt-in distant shader selects one of 32 source-raster projections,
tilts the billboard toward the camera about the true tree's mid-height,
and transforms actual rasterized object-space source normals using
the original tree instance rotation/scale, not face-camera illumination.
No artificial albedo gain. It keeps two triangles per distant instance
and does not cast rotating billboard shadows; actual near/mid geometry
still casts shadows. Actual imported mip/alpha and lighting result requires
matched camera review. Existing 32 near / 64 mid global visible-instance
budget preserved across both species, aggregate source faces no larger
than previous spruce-only maximum. Separate far per-tile species batches
hide the exact site ID when assigned to either actual source near or mid.
No physics code, collider count, scoring, RNG sequence or authored layout
changed (the same existing sampled slopes are reused). Web pilot assets
excluded by export preset; original Web path remains unchanged.

## Before acceptance

1. Fresh Godot 4.8 headless import with source maps present; check any
   new shader warnings, force lossless color and raw data maps and actual
   alpha-tested mip preservation. Run `tests/swiss_source_forest_qa.gd`
   against real source project. It checks actual imported near/mid meshes,
   source and derivative hashes, source alpha/color/tangent preservation,
   deterministic habitat selection and unchanged site records/colliders.
   A controlled 128-site fixture on a single actual Swiss DTM collision
   tile exercises real internal production batching, 32/64 aggregate
   source thresholds and two real Jolt ground-root witnesses; it is not
   the complete production scene layout or native GPU acceptance.
2. Run existing Swiss mature spruce and valley art QA with opt-in flag
   disabled and full existing gameplay tests. Add an exact full-stage
   lookdev flag layout/route test and native GPU per-species instance
   readback. Compare exact old vs new physical site IDs, count, root
   position, radii, mass and gameplay/launch state before promotion.
3. Render matched actual five Swiss macro board camera views with and
   without forest flag (same terrain, camera, environment, lighting and
   fixed world pose). Add close spruce/pine transition and overhead drone
   views. Evaluate distant color/shape consistency, no neon green, no
   LOD popping, actual stable contact roots. Native Forward+ and actual
   browser remain separate proofs; software Compatibility is not either.
   Profile GPU/CPU, visible instance counts/draw calls and pack sizes.
4. Only after full QA, screenshot acceptance and real release gates
   should the flag be considered for default. Do not equate CPU raster
   coverage measurements with a perceived final visual improvement.

The recipe, source evidence and binary files are durable on this feature
branch; no release or Pages changes are made here.
