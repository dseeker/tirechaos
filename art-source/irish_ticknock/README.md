# Actual Irish daylight source: Ticknock04

Photographer Savva Zakharov, Poly Haven, [Ticknock 04](https://polyhaven.com/a/ticknock_04), [CC0](https://polyhaven.com/license). Provider GPS 53.246948, -6.236076, Dublin uplands, 21 EV, source white balance 5400K. Exact source provider metadata retained. The original source asset is **not** in the Godot project/import/export tree. The optional native game asset is a clearly identified derivative.

- Original exact 2048×1024 Radiance HDR, 6,541,956 bytes, provider MD5 bc6b0a21091df49efba0003a43dc3a25, SHA256 f20782cb9ad62b17aa2238290c4e28622d3cb1a03d3f48884443ca34b4477943. Original URL https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/2k/ticknock_04_2k.hdr.
- Derivative source-only sky HDR 2,355,439 bytes, SHA256 1643f9210f82c5910dcab0de7f3f4a066995736f21c54c4657e216e87fad79e1. 824,464 original clear source RGBE rays remain byte-exact (78.627% of upper hemisphere); actual photographed land, trees and ground rays deliberately excluded and replaced with a smooth optical continuation from measured unoccluded sky and ground radiance. The continuation is not claimed to be a photograph of the sky behind blocked rays. No source pixels or generated scenery used in playable terrain. No stretched repeated horizon row.
- Original sky bright cloud opening is 247.588° / 22.939°; 1° horizontal cone-to-sky ratio .00090, no hard sun. Retained clear derivative broad 20° opening centroid 232.6156° azimuth / 39.4967° elevation, ratio .1674 horizontal, approximate RGB-derived CCT 8792K. The optical calibration is relative source evidence, not absolute measured geographic illuminance. At the same radiance ceiling 2.8, source diffuse horizontal luminance 3.216 versus existing Sunflowers1.392; native source IBL .62 gives ~1.43× existing diffuse. Broad cloud fill 5500lux,8500K,18° angular diameter. Existing game quality, tone and exposure unchanged; actual native raster editorial still required.
- The same exact derived texture is used for visual sky, IBL and real lake/brook reflections; existing clear afternoon takes precedence if independently selected, original stock sky otherwise. Native-only default OFF `--irish-ticknock-daylight-review`; explicit OFF and dependency OFF wins. No Web texture payload addition.

Reproduce with Python 3, numpy, scipy, Pillow:
```
python analyze.py
python derive.py
sha256sum ticknock_04_2k.hdr ticknock_04_directional_sky_v3.hdr
```
Expected SHA above. Copy only the exact verified derivative to `godot/assets/skies/ticknock_04_directional_sky_v3.hdr`. The two Python scripts make diagnostic source previews and numeric receipts; previews are not game renders. Existing source and derived receipt are complete.
