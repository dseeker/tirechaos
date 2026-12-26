# Optional official DSM-informed Schlern roof geometry

The actual matched Dolomite hut-art capture showed that changing material
and shallow window/eave details alone leaves generic, box-like buildings.
Rather than invent taller or steeper roofs, this prototype checks official
surface-height observations against the existing exact bare-earth DTM.

## Actual data and limits

Source: [Autonomous Province of Bolzano – South Tyrol DSM 2.5m](https://data.civis.bz.it/dataset/modello-digitale-della-superficie-dsm-25m),
[official WCS resource](https://data.civis.bz.it/dataset/modello-digitale-della-superficie-dsm-25m/resource/68c8660e-5909-4ff4-ac00-15dcb09f0301),
CC0 1.0, metadata release 2006-06-30. This is a coarse dated surface model,
not a new building survey. The checked-in WFS footprints are actual but 2D
and only contain a `topOfConstruction` reference label, not roof heights.
The 0.5 m populated-area surface coverage was tried at four actual plateau/
hut locations (1151781, 1006994, 1015228, 1142484); all returned only nodata.
It is not used. No assumption of missing 0.5 m coverage elsewhere.

On 2026-12-26 the reproducible converter obtained a bounded 15,729,164 byte
official float32 DSM GeoTIFF crop containing all 55 actual footprint records.
2,062 × 1,437 source posts, EPSG25832, 2.5 m, anchored exactly to the
existing lossless measured DTM (row650/column1271). Raw GeoTIFF SHA-256
`d745b9e3d143445d993da3c30b29f7851fb3cca5d25d30d13eeb1855e6fecb97`.
A second independent download returned exactly that same SHA-256.
The original DTM bit reconstruction was independently verified before
sampling. The extracted manifest includes the exact WCS URL, source hashes,
geotransforms, original source footprint JSON hash and all 1,148 actual
paired DSM/DTM sample values, indices and interior clearances. The
raw 15.7 MB raster is not bundled or fetched at runtime; it can be
downloaded directly using the recorded exact URL.

```bash
/usr/bin/python3 godot/tools/prepare_schlern_roof_dsm.py --godot godot \
  --out /tmp/roof-samples.json --raw-out /tmp/schlern-dsm-crop.tif
```

Measured DSM raster pixels are not individual surveyed roof vertices. The
algorithm requires positive height above exact DTM, valid center clearance
inside the footprint, enough non-edge samples on both roof halves and low
robust fit residuals before inferring even a simple gable. Protected main/
companion remain the existing photo-led authored structures. For a weaker
second tier, maintain the entire **authored** gable rise and axis and allow
only a bounded median height residual offset if enough source returns
agree. The full policy, rejected reason and actual fit metrics are in
`schlern_roof_dsm.json`.

Exactly one ordinary footprint supports a confident coarse gable
interpretation:

| Source ID | Interior returns/inliers | Eave absolute m | Rise m | Inferred pitch | RMSE |
|---|---:|---:|---:|---:|---:|
| 1006994 | 15 / 15 | 2352.084 | 2.370 | 25.46° | 0.474 m |

Three others support **height-only calibration**, not measured shape or
pitch:

| Source ID | Return count | Median height shift | P90 residual | Authored rise retained |
|---|---:|---:|---:|---:|
| 1141438 | 7 | −0.703 m | 0.972 m | 0.976 m |
| 1142484 | 7 | −1.314 m | 0.842 m | 0.994 m |
| 1151781 | 8 | −1.264 m | 0.676 m | 1.036 m |

All other 51 buildings retain their existing original authored roofs,
including both protected photo-led structures. The source date and spatial
resolution mean sparse/changed building data cannot be recovered
confidently. A denser raw LiDAR/DSM survey or independently registered
oblique photography is the next avenue, not stronger fictional geometry
labeled as measured.

## Game opt-in and verification

Use `--dolomite-measured-roof` plus the existing
`--dolomite-survey --dolomite-survey-mapped-plateau` stage. This is not a
world-preview or release default and is independent of the earlier
`--dolomite-hut-craft` palette experiment. Source and terrain identity must
match before a hint is considered; actual measured-ground center/datum
mismatch over 12cm, invalid geometric range or low confidence fails closed
to original authored geometry. The loader never downloads anything.
For the four accepted buildings only, the actual structural visible mesh
and its exact exterior collision faces are regenerated together from the
height hint. Footprint positions, source seating, terrain, target identities,
score and stream rules are not modified; this is deliberately not a
visual-only protrusion over unchanged colliders.

`godot --headless --path godot --script tests/dolomite_measured_roof_mesh_qa.gd`
constructs all 55 actual source-record buildings with exact source-derived
height offsets and tests fallback, protected structures, geometry/collider
agreement, unchanged footprint extents and four accepted hints.
An actual matched real-stage visual review, physical contact/streaming
verification and gameplay acceptance are required before promotion.
