# Everest native scenic-vista pilot
Opt in with `--everest-scenic-vista` on native Forward+ only. Web, Compatibility,
and default behavior remain unmodified. No production acceptance is implied.

* A 41.28 × 41.28 km sampled GLO-30 exterior field surrounds the unchanged
  7.68 × 7.68 km playable rectangle. **120m** exterior samples, not new 30m
  terrain and not invented high-resolution cliffs; the original inner terrain
  remains 30m. The outer boundary is 16.8 km past each playable edge, beyond
  the normal 12 km chase camera far plane and the review's 15 km far plane.
  Exact 30m seam posts are shared. Exterior is strictly render-only; no
  bodies, collision, ground queries, launch sites, scores or progression.
* Original manual daylight exposure and directional sun are retained.
  The high-alpine art pass uses a clear zenith/horizon gradient, distant
  atmospheric haze and stronger separation of darker exposed rock from
  bright snow, guided by the actual terrain normals and material shape.
  The existing measured-grid inner directional horizon mask is bounded to
  the original map; it is not clamped onto the exterior.

## Actual photography used for direction (not runtime assets)
- [Mount Everest North Face, Carsten Nebel, 2005](https://commons.wikimedia.org/wiki/File:Mount_Everest_North_Face.jpg),
  CC BY-SA 3.0: deep clear blue sky, near-black shaded gullies, warm exposed
  strata, bright snow faces.
- [Everest summit, Everest Peace Project, 2006](https://commons.wikimedia.org/wiki/File:Everest_Peace_Project_-_Everest_summit.jpg),
  Lance Trumbull / EverestPeaceProject.org, CC BY-SA 3.0 US: rich high-altitude
  sky, exposed rock bands, cloud and snow contrast.

These references were inspected, not copied into the game or used as
geographic textures. Clouds and fine photogrammetric rock detail remain
future work; the current DEM cannot resolve them. Real alpine photography
is not a guarantee of matching time, solar position, viewpoint or weather.
Copernicus source license, tile hashes and exact encoding in
`godot/assets/elevation/everest/NOTICES.txt` and
`everest_scenic_manifest.json`; reproducible builder
`godot/tools/build_everest_scenic_vista.py`.

## Verification contract
Headless geometry test checks exact perimeter, extent, no external collision,
original loaded collider arrays and bounded triangle budget. Matched native
Forward+ four-camera captures use the same inspection fixture and unchanged
parked tire; screenshot aesthetics must be reviewed, not reduced to luminance.
Actual natural UI launch regression is separate from visual capture; no
forced settlement or timeout-result mutation. CPU Vulkan is not a native GPU
performance benchmark.

## Second material-only opt-in review
The first matched native Forward+ review (Actions run 51973225949, source
`e4827dc5e1fd564127c02861c3b92fbd9ac334e3`) demonstrated actual removal of
visible map cutoffs in both flank views. Its sky and foreground snow remained
muted relative to the reference photos. This narrow follow-up changes only
the opt-in sky tint and terrain albedo/morphology mask: clearer blue, brighter
snow on genuinely gentler slopes, sharper exposed rock boundaries. Original
photometric exposure, directional light, terrain geometry/data, playable
bounds, physics and default/Web behavior are unchanged. Matched actual native
poses determine aesthetic acceptance; no claim of photorealism or measured
native GPU performance.
