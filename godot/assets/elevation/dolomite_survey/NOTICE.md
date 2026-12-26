# Actual Schlern/Petz official terrain source

Province of Bolzano–South Tyrol / Office of Territorial Planning and Cartography, Digital Terrain Model (DTM 2.5m), creation 30 June 2006 from official airborne LiDAR acquisition. **CC0 1.0 Universal** as explicitly documented by the official dataset metadata, not a third-party assumption.

- Dataset: https://geonetwork1.civis.bz.it/geonetwork/geonetwork/api/records/p_bz%3AElevation%3ADigitalTerrainModel-2.5m
- Official open data: https://data.civis.bz.it/it/dataset/modello-digitale-del-terreno-dtm-25m
- Survey technical description: https://natura-territorio.provincia.bz.it/it/modelli-digitali-di-elevazione
- Official WCS: https://geoservices9.civis.bz.it/geoserver/wcs
- CC0: https://creativecommons.org/publicdomain/zero/1.0/

Actual unmodified source was downloaded on 2026-12-25. Original source GeoTIFF SHA256, exact WCS subset URL, source CRS, GeoTransform, original complete Float32 hash and lossless packed encoding/reconstruction details are recorded in `manifest.json`. Raw TIFF not bundled; reproducible `tools/prepare_dolomite_survey.py` verifies original SHA and every source Float32 bit. Original measured terrain post spacing2.5m, regional orthometric heights. Game offset subtracts900m only; no vertical/horizontal compression or procedural terrain change. Near 1m rendering/collision uses bilinear interpolation of real 2.5m source, not a claim of newly surveyed 1m detail. Complete actual 5.12km square and 1.6km exterior apron use measured source; optional candidate lower basin milestones are derived from real source elevations/slopes and do not guarantee a route. Desktop opt-in pilot; normal fictional stage remains separately selectable.
