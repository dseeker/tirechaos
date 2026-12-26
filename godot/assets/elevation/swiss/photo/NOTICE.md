# Geographically registered Swiss aerial photography

**©swisstopo — Federal Office of Topography swisstopo**

The optional visual layer uses the [official SWISSIMAGE orthophotomosaic](https://www.swisstopo.admin.ch/en/orthoimage-swissimage-10), 2022 2 m RGB Cloud Optimized GeoTIFF product from the [official STAC catalog](https://data.geo.admin.ch/api/stac/v1/collections/ch.swisstopo.swissimage-dop10). The product metadata describes the 10 cm collection with two resolution variants; this implementation uses the 2 m RGB assets only.

The [swisstopo free geodata OGD terms](https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices) allow redistribution, commercial use and processing, with mandatory source credit. This imagery is not represented as CC0 nor as a scan of all vertical rock faces. Use and derivative assets must retain the source credit. The jurisdiction is Switzerland; the actual area is around Parsenn, not an invented survey.

The exact 121 source files and provider SHA-256 multihashes, each verified against the complete official bytes, are pinned in `swiss_photo_manifest.json`. All 500² source images have native 2 m pixel area, EPSG:2056 and consistent north-up geotransforms; their masks are fully valid. The selected 2022 collection is the nearest uniform aerial vintage before the already implemented 2023 swissALTI3D DTM, and its imagery does not replace or create elevation measurements.

- World extent 10,240 × 10,240 m, identical to the existing Swiss true-scale DEM.
- LV95 rectangle [2776000,1185760,2786240,1196000] (W,S,E,N); anchor [2780960,1190720].
- Godot world x east/z south, northwest edge (-4960,-5280), UV (localXZ - minXZ) / 10240. No reflection or imagery offset.
- Native mosaic clipped to exact 5120² 2 m cells then area-averaged to 2048² (5 m/pixel) desktop and 1024² (10 m/pixel) Compatibility JPEGs. Both output hashes in the manifest; original source bytes are not bundled.
- The photograph includes real illumination, shadows, vegetation, snow extent, buildings, and waterways visible from above. Its bounded chroma/luminance transfer is a visual macro-tint, **not** physically intrinsic albedo, actual mapped collision, actual photographed water physics, or a replacement for the authored snow season. Local microtexture, normal maps, terrain height, surface traction, authored gameplay ponds and tire/terrain collisions are unchanged.
- Opt in with `--swiss-photo-macro` for render comparison before promotion. `--no-swiss-photo-macro` defeats the explicit flag. Baseline stays unchanged. Source assets and documentation are included in export; desktop 2048 JPEG excluded from Web, which uses only the 1024 variant.

Reproduce with system Python GDAL/NumPy/Pillow:
```sh
/usr/bin/python3 godot/tools/prepare_swiss_orthophoto.py --out /tmp/swiss-photo --pinned-manifest godot/assets/elevation/swiss/photo/swiss_photo_manifest.json
```
