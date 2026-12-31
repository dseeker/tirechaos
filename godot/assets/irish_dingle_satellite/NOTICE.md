# Optional Dingle exterior source colour

Contains modified Copernicus Sentinel data 2024. [Copernicus Sentinel data legal notice](https://ewds.climate.copernicus.eu/licences/ec-sentinel). Acquired through the open [Sentinel-2 Cloud-Optimized GeoTIFF archive](https://registry.opendata.aws/sentinel-2-l2a-cogs/) and [Earth Search item S2B_29UMT_20240519_0_L2A](https://earth-search.aws.element84.com/v1/collections/sentinel-2-l2a/items/S2B_29UMT_20240519_0_L2A), 19 May 2024.

Exact actual geographic footprint of the separately credited Dingle layered
uplands GLO30 crop, same 233×227 native DEM posts and actual 180-degree
adapted game transform. Original Sentinel RGB 10m / SCL 20m are nearest
reprojected to 699×681 geographic subcells (~9.5×10.3m), then valid source
reflectance aggregated 3×3 into 233×227 relative macro cells. SCL classes 4
and 5 only, two clear RGB nodata excluded. No cloud, shadow, water or other
invalid fill. 51,639 /52,891 target cells have ≥5/9 clear source subcells,
coverage alpha 97.47% mean. Invalid cells are neutral signal and zero alpha.
Not a direct aerial photograph baked on the scene; relative luminance/colour
modulates existing PBR only in the actual exterior where true source terrain
dominates. No paint on playable terrain, no new water or physical changes.

See `SOURCE-MANIFEST.json` for source URLs, exact affine, original raw and
derived hashes, relative signal quantiles and terrain source hash. The
reproduction script and exact source item metadata are in
`tools/irish_dingle_satellite_source`. Run GDAL nearest extraction as recorded
there; source TIFFs remain publicly available and independently hashable.
