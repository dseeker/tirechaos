# Actual top-facing glacial source relief maps, source-only research hold

Direct derivative of actual CC0 Heuglinbreen Spring2020 (Richard Hann, NTNU / DataverseNO, DOI https://doi.org/10.18710/KLISS5, CC0 https://creativecommons.org/publicdomain/zero/1.0/). Representative Svalbard, not Mt Everest. No game runtime, collision, elevation, terrain shader or public marketing change.

Input exact source metric open terrain GLBs (verified original OBJ vertices and UV/face corners and decoded source photo pixels) from prior research commit 3b4e2d411303f29381df58f271cba3d8c82d2ddf. Actual source triangles screened upward normal y>=.78, measured source projected anisotropy <=3, minimum source pixels/m >=2 and face aspect <=7. Actual source patch selection required 100% qualifying source triangle coverage, no hole filling or newly measured points. No fully valid 16/24m square was found; four valid 8/12m patches retained.

Native 0.25m raster interpolants, underlying actual approximate triangle spacing 1.08–1.85m; **no newly measured sub-grid detail**. Exact independent second barycentric cross-product solution agrees y<=7.11e-15m and UV<=3.33e-16 for every retained interpolation on already original-source-verified triangles. Full `.npz` stores actual source original face IDs per raster sample, source UV, world X/Z, measured source interpolated Y, fitted plane, exact de-trended residual and visual filtered residual. 0.5m sigma smoothing only removes face-edge artifacts from interpolated residual, no exaggeration. Actual derived visual normal encoding R=-dH/dworldX, G=-dH/dworldZ, B=+normalUp, normalized; explicit frame required when sampling. Height16 is linear normalization within recorded actual min/max; no terrain displacement claim. Projected source photo uses bilinear real linked source atlas RGB, includes baked illumination; it is **not** calibrated intrinsic albedo or source PBR. Source texture quality remains visibly low-res at close range. No seamless tiling, faux ice solid or synthetic cap.

| Actual source crop | Span | Source faces | Filtered relief range | Normal p95 | Approx underlying triangle spacing |
|---|---:|---:|---:|---:|---:|
| Crevasse | 12m | 42 | 2.184m | 25.6° | 1.852m |
| Crevasse | 8m | 39 | 1.315m | 21.6° | 1.281m |
| West wall | 12m | 77 | .811m | 10.4° | 1.368m |
| West wall | 8m | 55 | .552m | 16.2° | 1.079m |

Proposed use after separate native source review: limited meter-scale real representative visual normal detail, oriented by real geographic glacier/terrain morphology, mask to actual regional snow/ice source, use legitimate close scan PBR for fine visible surface, retain actual Everest Copernicus geographic DEM and collision exactly. No raw image luminance as albedo, no foreign region skyline/source shape replacement, no radiance-to-height inference. No aesthetic adoption without actual matched game screenshot and physical invariance evidence.

Review board actual source data only (source photographed resampled RGB, exact derived normal, exact height16 display). Each map and measured grid exact hashes in TOP-SOURCE-RELIEF-MANIFEST.json. The script uses previously acquired exact original source arrays and source quality metrics; provenance and reconstruction process in parent RESEARCH.md. Raw full source archive deliberately not included.
