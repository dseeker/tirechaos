# Everest actual dated Sentinel source qualification — 2026-12-28

**Actual public source AOIs, not an orthophoto or 2017 snow state.** The 2017 4 m Pléiades measured relative terrain remains separate and unresolved vertically. The 2024 Sentinel source is a dated macro material reference only. Original game material/terrain/physics/defaults unchanged; no hosted workflow. Official [Copernicus Sentinel licence](https://ewds.climate.copernicus.eu/licences/ec-sentinel) permits free/full/open access and adaptation/distribution subject to attribution: **Contains modified Copernicus Sentinel data [2024]**. Provider [Earth Search Collection-1](https://github.com/Element84/earth-search/blob/main/docs/collections/sentinel-2-l2a.md), [AWS Open Data registry](https://registry.opendata.aws/sentinel-2-l2a-cogs/). Exact product/item and band hrefs in prior metadata record SHA `84699535b2b442ee8259b7c5ab8d1c40743208d30883d9dd4012a8f8bca747ef`.

## Bounded actual SCL then RGB

`tools/acquire_everest_sentinel_aoi.py` only uses explicit HTTP206 COG byte ranges, aborts non-206 before reading a full body, and reserves each exact byte range against a cumulative 24 MiB cap. Actual two VL scene acquisitions including tiny header diagnostics total **21,012,348 requested and received bytes**, below 25,165,824 bytes cap. No full COG transferred (one RGB remote file itself over 242 MB). Every actual source range has recorded URL/offset/size/SHA256; all decoded native windows were independently compared byte-for-byte to GDAL reading the exact same staged sparse TIFF ranges, with source EPSG32645, actual header geotransform, native Deflate/horizontal predictor verified. SCL native blocks 512×512 and RGB native blocks 1024×1024; initial RGB header mismatch stopped before any pixel block transfer, then corrected parser accepted exact observed native layout, budget accounted for diagnostic header requests. Actual GDAL RGB scale .0001, offset −.1 agrees with STAC on each source band. Source raster nodata 0. No resizing to an unsupported high-resolution source.

The 20 m classified SCL first window was accepted only for strict clear nonvegetated (class5) / snow-ice (class11), rejecting nodata, clouds, cloud shadow, dark/uncertain and other classes. Qualification required ≥70% stage and measured-relative source overlap before any native 10 m RGB. Native RGB validity additionally requires all bands nonzero, positive calibrated reflectance ≤1.2, valid SCL and exact geographic stage mask. Both dates qualified. The 773×773 RGB windows and SCL windows were acquired only as exact COG blocks intersecting the AOI. Exact per-date source calibration, masks, class histograms, compressed block hashes and independent GDAL checks are in `benchmarks/descent/everest-open-relative-relief/sentinel-dated-source/` evidence records.

| Actual product | SCL clear 5/11 stage | SCL measured overlap | RGB+SCL valid stage | RGB+SCL measured overlap |
|---|---:|---:|---:|---:|
| `S2A_T45RVL_20240401T045819_L2A` | 88.3816% | 97.3466% | 86.5485% | 95.4428% |
| `S2B_T45RVL_20240317T045840_L2A` | 87.9076% | 87.8548% | 82.0386% | 81.8754% |

April actual valid native SCL counts: 18,668 nonvegetated, 491,118 snow/ice; median calibrated RGB .7855/.7879/.7824 and median normalized chroma .3353/.3345/.3305. March counts 58,451 nonvegetated, 424,771 snow/ice; median calibrated RGB .5928/.6060/.6024. The two dates share 437,989 strict valid native RGB posts, 40,419 (9.23%) disagree in SCL class. Therefore **select April 1 only**; March retained separately as independent later-date cross-check. The exploratory valid-only average generated during acquisition is not selected material and is not included in the source package; do not blend different observed snow states. The finalized evidence explicitly records this diagnostic conflict and code now emits separate dated arrays/coverage diagnostic without a composite.

## Exact single-date source reference package

`tools/finalize_everest_sentinel_chroma.py` pins exact calibrated native arrays (April SHA `5874f1b263184a068a01935df0b325622c6ae777c08bc1fe3f91b0a555baba84`, March `966d14045e15267ce8dda7b731525ef2541d1d7ef07ad3f880b278da7dde707f`). It preserves April's actual source RGB reflectance/validity/class separately and projects to the existing game local 10 m tangent posts via exact nearest native source pixel (no interpolating across invalid/source-class boundary). Selected local grid is 769×769, origin X−3840/Z−1920, 509,856 strict valid posts (86.2174% stage grid, 95.3003% measured-relative overlap). Its source-class counts are 18,700 SCL5 and 491,156 SCL11. April is not 2017 terrain acquisition and the dominant 20 m snow/ice class mixes visibly exposed rock stripes; it cannot prescribe universal white paint.

The selected source macro color is **normalized reflectance chromaticity ratios only**. Native reflectance (including luma) remains evidence, not a projected material image or baked light. Invalid chroma zero with explicit alpha0; valid alpha255. Class texture 0 invalid, 128 SCL5, 255 SCL11. Exact selected reference manifest SHA `12c7b5055a429128794fa1d6202201852d4e0386f24b79259e8c217597b92d6b`; lossless chroma PNG `c75860892ff1c89c951d4c960d010dce7ec0dd23a427d3200a92a76195a94fac`, class PNG `97abd5e2c637bb5ac1e3ad0bf621945d6518c66b8eb5e2639e18c4d3f4a0044e`, data NPZ `539bc1b5efad06b4421f3e61851cdab332dfc288248cd23c240c2d1e33b3f520`, cross-date conflict NPZ `dcc5f2353f70986fb87a11918d5bf2d2e175065222cd03019ce50394562c6507`. The calibrated open source arrays remain preserved in the local evidence/source package, not normal exports. The metadata, range ledger, decoded window evidence and selected manifest are sufficient to independently reconstruct the source.

Actual dated reference board compares the same 960 m geographic tile top-down source reflectance display (simple gamma, no source material applied) and non-playable Godot oblique frame. Actual local source valid fractions in summit 97.7%, southwest 93.1%, western ridge 93.3%. Clearly different viewpoints; not same-camera photo realism grading. The dated source data provide a real external reference for snow-rock distribution, but no current or absolute terrain reconstruction.

```sh
# In exact existing checkout; metadata and earlier measured-relative NPZ are already verified.
cd godot
/usr/bin/python3 tools/acquire_everest_sentinel_aoi.py \
 benchmarks/descent/everest-open-relative-relief/future-sentinel-metadata.json \
 assets/elevation/everest/everest_manifest.json /tmp/everest-relief/everest-relative-candidate.npz \
 /tmp/everest-sentinel-aoi --phase scl
# Only after both exact SCL coverage tests warrant RGB, still within same ledger cap:
/usr/bin/python3 tools/acquire_everest_sentinel_aoi.py \
 benchmarks/descent/everest-open-relative-relief/future-sentinel-metadata.json \
 assets/elevation/everest/everest_manifest.json /tmp/everest-relief/everest-relative-candidate.npz \
 /tmp/everest-sentinel-aoi --phase rgb
/usr/bin/python3 tools/finalize_everest_sentinel_chroma.py \
 benchmarks/descent/everest-open-relative-relief/future-sentinel-metadata.json \
 assets/elevation/everest/everest_manifest.json /tmp/everest-relief/everest-relative-candidate.npz \
 /tmp/everest-sentinel-aoi /tmp/everest-dated-reference
```

No automatically projected source material or physical change is implied. The later private native material-only review, if successful, must retain original PBR luma/detailed material role behavior, soft slope-qualified dated class prior, explicit hard source validity and old fallback, and separately report actual visual merit without assuming source snow brightness is a universal albedo tint.
