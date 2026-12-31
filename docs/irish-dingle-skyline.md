# Irish Dingle visual skyline

The fictional Irish Meadows now has an optional continuous, geographically sourced visual-only surrounding landscape instead of repeated procedural outer hills. The playable 1.44 × .96 km footprint and its collision, score, water, terrain state and all route geometry are unchanged. The full 4.64 × 4.16 km existing visual rectangle remains unchanged; only the outer visual strips use a real inland Dingle Peninsula source, with an exact physical seam and 720 m smooth transition to the source. 32 m visual tessellation approximates native source spacing 28.50 × 30.91 m. The data are a DSM, not a bare-earth 2m survey of the playable Irish landscape. Horizontal local WGS84 tangent-plane adaptation 1:1, vertical 0.55 and +8 m for the game scale. No missing data or generated replacement source; no satellite image overlay or new physics.

## Provenance and legal notices
[Copernicus DSM public source and license](https://documentation.dataspace.copernicus.eu/APIs/SentinelHub/Data/DEM/resources/license/License-COPDEM-30.pdf), [official dataset documentation](https://documentation.dataspace.copernicus.eu/APIs/SentinelHub/Data/DEM.html), [AWS registry](https://registry.opendata.aws/copernicus-dem/).

Produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved.

The organisations in charge of the Copernicus programme by law or by delegation do not incur any liability for any use of the Copernicus WorldDEM-30.

The complete crop (23707 native posts, exact original Float32 binary, no NoData, 15.54–443.47m) was extracted from public tile `Copernicus_DSM_COG_10_N52_00_W011_00_DEM` with exact raw source SHA256 `7437dfedda4c3d1cfa39f628316daba2449bff69781fe2fe3cdf122ee209e3ec`. The source and derived hashes, exact source transform, units, crop, attribution and conversion geometry are documented in the asset manifest.

## Actual geometry qualification
All 17,700 positive/negative 32m ring queries finite and inside the verified crop; all 12,804 distal samples exactly equal the adapted real source. The 600 playable seam posts exact with sub-micrometre change 1cm outside; explicit OFF all 17,700 original ring heights and 740 normals exactly unchanged. Complete sampled playable height digest exact restored-far `21287ba16e1cbe0cc1387ba3d505a8bdb773e85834705e5309fdf221a82c66b5`. Positive ring max 246.72m vs 166.15m old including transition, 14,543 queries differ >5m. Geometry-derived skyline directions >1° different: 10 at opening, 9 midfield, 8 lower. These are geometry measurements, not matched native screenshots or photoreal editorial acceptance.

Reference image target: [Irish countryside in the Dingle peninsula, Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Irish_countryside_in_the_Dingle_peninsula.jpg) (separate photo reference, not embedded asset).
