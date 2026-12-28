# Everest: verified open 4 m source and offline 5 m relief experiment — 2026-12-28

**Status: source acquisition and offline geometry only.** No new game mesh, shader, collision, controls, release, or GitHub Pages deployment. The shipped 7.68 × 7.68 km GLO-30 world is unchanged and remains the only physical authority. This follows the earlier `EVEREST-HIGHRES-SOURCE-AUDIT.md`; an actual ordinary public download of a candidate previously inaccessible has now succeeded.

## Exact source and rights

Étienne Berthier (2022), *Pléiades DEM of 23 March 2017 – Khumbu region, Nepal*, [DOI 10.5281/zenodo.6979691](https://doi.org/10.5281/zenodo.6979691). [Zenodo machine record](https://zenodo.org/api/records/6979691), [DataCite machine record](https://api.datacite.org/dois/10.5281/zenodo.6979691), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The original Pléiades observation is dated 2017-03-23. The producer documents four-metre grid posting, UTM45/WGS84 and Ames Stereo Pipeline processing. The [peer-reviewed paper](https://doi.org/10.5194/tc-17-3251-2023) independently explains the stereo source and limits the orthoimage licence separately. No restricted Pléiades imagery is acquired, copied, or used. The output's changes are the reprojected local grid, valid-only sampling, measured relative relief, inward seam transition, and diagnostic geometry/hillshade. A game distribution must retain this attribution and link.

- Ordinary public [exact file](https://zenodo.org/records/6979691/files/Khumbu_2017-03-23_DEM_4m.tif?download=1); successful HTTP 206 TIFF sample and full HTTP 200 on 2026-12-28, no login.
- `Khumbu_2017-03-23_DEM_4m.tif`: 91,262,018 bytes; published MD5 `44802a17c0272233d95e08188ca19488` matches; SHA-256 `33d2a79bcf2e20bb7bf502ac6abaa4f818ecaf4c737992d008d7a4ee6c5bec30`.
- Actual raster: Float32, EPSG:32645, 5093 columns × 4478 rows, RasterPixelIsArea, origin (473954,3101266), step (4,-4) m, -9999 nodata. Worldwide grid bounds are not coverage assurance. Entire delivered raster has 12,709,572 valid / 22,806,454 cells. Only 47.47% of the existing stage's original posts have four valid neighboring native pixels. The existing game's summit post does have source observations.
- The GeoTIFF and archive document horizontal WGS84 but not an explicit vertical CRS. ASP ordinarily emits ellipsoid heights ([official point2dem documentation](https://stereopipeline.readthedocs.io/en/stable/tools/point2dem.html)); paper figures report geoid heights. Neither alone proves the archived raster's vertical datum. Source-window raw range 5811.84–8818.10 m is **unconverted**, not compared to the game's orthometric height as an absolute value. No inferred vertical correction is used. Official [NGA EGM2008 PROJ grid](https://cdn.proj.org/us_nga_egm08_25.tif) has an accessible public range and [public-domain lineage](https://github.com/OSGeo/PROJ-data/blob/master/us_nga/us_nga_README.txt), but should be applied only after confirming the source vertical reference and co-registration; the grid was not applied in this experiment.

| Existing 7.68 km stage quadrant | Actual 4 m support at old posts | Relative candidate active area |
|---|---:|---:|
| Northwest | 98.54% | 95.70% |
| Northeast | 31.30% | 29.68% |
| Southwest | 45.79% | 41.44% |
| Southeast | 13.60% | 12.16% |
| Overall | 47.47% | 44.77% |

## Source-only mapped triangles

`tools/build_everest_relative_relief.py` requires exact source and shipped baseline/manifest hashes. All coordinates use the original stage's WGS84 local tangent frame (27.988 N, 86.925 E; east +X, south +Z; previous extents preserved). It transforms each 5 m local post to UTM45 and samples source pixel centres with a four-valid-neighbour gate. Output local spacing is **5 m**, not a claim of exact original 4 m vertices; 5 m divides the original 30 m cells and preserves their triangle diagonal. Neither high-frequency noise nor fabricated features are added.

The candidate is **relative relief**, not absolute surveyed geometry: subtract the source's own same-coordinate 30 m triangle interpolation (removes source absolute offset and large-scale mismatch) and add the locally measured residual to the unchanged old stage. The measured residual is used only with valid source at both sampling and interpolation-control points. An inward 7.5 m safety margin plus 30 m smooth taper ensures any triangle touching unqualified source is wholly unchanged; no value is interpolated across voids. All original 30 m vertices remain byte-identical to original values, uncovered points are exactly old geometry, and the 5 m fallback triangles remain coplanar to the old triangles. Source quality is not certified by coverage alone.

Output geometry covers 44.77% of the stage in the activated region, with 40.00% full-strength relative detail. Of 1,869,204 fully qualified explicit 5 m triangles, actual facet slopes above 60° rise from 1.351% to 3.530%; slopes above 70° rise from 0.0652% to 0.4788%; 99th-percentile facet grade rises from 61.08° to 66.54°. Core measured residual reaches −37.46 / +42.70 m (extremes require independent stereo-quality/outlier checking). The change exposes fine ridges and crevasses inside the measured footprint, but large-scale 30 m shape remains and visible faceting remains at real gaps. No statistical or visual claim of a fully photoreal stage.

The script emits an explicit old and relative tile mesh for the summit (4,1) and southwest summit (3,2) 960 m source windows, 73,728 triangles each (5 m mesh). Diagnostic board uses identical hillshade light and matched locations; not game screenshots or orthophotos. Candidate source array, geometry, masks and two images generated twice with all eight outputs byte-identical on the local GDAL/NumPy pipeline. No raw raster or bulk prototype output is committed; regenerate from verified public source. SHA-256:

- Candidate NPZ (geometry + masks): `5be6b9d43a7316fccbd227f73e4aef960e828098204301941857c25a3619daab`
- Full-stage diagnostic board: `134156e90486e18f09d8b3ef836cdfd3222c4d62e190031b5d7417cca8fea80c`
- Matched geographic close-up hillshade board: `4a892132743a9df09f73f019973a1a17c61ad95364b47d9548a59a0aff39780a`
- Original and derived metrics are committed alongside this note. Raw exact public source remains independently downloadable.

```sh
# Debian /usr/bin/python3 with GDAL, NumPy, SciPy, pyproj and Pillow.
cd godot
/usr/bin/python3 tools/build_everest_relative_relief.py \
  /path/to/Khumbu_2017-03-23_DEM_4m.tif \
  assets/elevation/everest/everest_dem_30m.tres \
  assets/elevation/everest/everest_manifest.json /tmp/everest-relief
```

## Remaining gates and missing sources

1. Establish exact archived vertical datum from the producer or unequivocal source metadata; if ellipsoidal, use signed NGA EGM2008 shift `H=h-N` in the exact local frame. Estimate robust stable-rock co-registration against suitable independent source, mask moving glacier/snow and voids, quantify uncertainty by steepness and inspect extreme stereo artifacts. Do not mix dates as if identical. No arbitrary constant or synthetic ridge.
2. The public 4 m source covers the old summit and much of the northwest, **not all four quadrants**. The previously audited [NASA HMA2 2 m](https://doi.org/10.5067/DARPX4AR2OYO) Imja/Lhotse Shar product remains a promising legally public-release candidate, but exact valid raster coverage is not known and prior authorized normal download required Earthdata login (401). No repeat/bypass. [Western Cwm 1984 aerial DEM](https://doi.org/10.5281/zenodo.7529309) is CC BY 4.0 and actual public 206 TIFF checked, but historic and geographically limited; not a current eastern or southeast fill. Public PGC EarthDEM 2 m is not a general Everest source: [PGC official access](https://www.pgc.umn.edu/data/earthdem/) restricts non-polar releases and identifies the Great Lakes as public subset. Not used.
3. For photographic materials, the referenced Pléiades orthophotos are restricted; do not use them. Investigate actual open calibrated Sentinel-2 10 m regional snow/rock chroma with validity masks, clearly not a high-resolution orthophoto or metre-resolution cliff geometry; retain licensed PBR rock/snow textures and measured source normals.
4. A separate experimental native runtime lane may implement source-corrected visual/collision geometry only after alignment and data quality review. Use matched visual and collision geometry on all playable tiles, height/ray parity across native source edges and old fallback, actual route and impact evidence, snow and avalanche collision tests, resolution/triangle streaming and physical GPU budget. Test multiple launch directions and near/far seams; no public default or physics change before evidence. No claim that Everest has final photoreal cliffs.
