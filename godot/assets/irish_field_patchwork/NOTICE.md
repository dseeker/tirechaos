# Representative Wicklow field art (not terrain data)

© Tailte Éireann and Environmental Protection Agency, National Land Cover 2018, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). [Official open-data item](https://www.arcgis.com/home/item.html?id=3f3cec799db545a684f1361ab433ab5e) and [EPA source](https://www.epa.ie/our-services/monitoring--assessment/assessment/land/national-land-cover-map/). The archived source query and crop are attributed in `assets/elevation/irish_mapped/NOTICE.md`.

This derivative retains the original categorical class bytes from the E722040–723480, N709640–710600 (ITM EPSG:2157) 1440 × 960m window of the existing 2m center-sampled source. Selection used predeclared vegetation/connected-hedge coverage scoring across candidate 80m grid windows, not a manipulated screenshot. The exact fixed translation into game coordinates is E = game_x + 722200, N = 710120 − game_z. No rotation or scale. This is a fictional terrain art transplant; the current physical OPW relief, hydrology, surface traction, tire physics, and progression remain separate. The classified map is not surveyed hedge precision or legal boundary data.

Original crop 720×480: 345600 class pixels; 14880 class5 hedge pixels, 74 connected source components. `hedge_roots.bin` stores 6951 representative class5 pixels preserved by Zhang–Suen thinning, plus a local actual class5 PCA angle byte per center. Every source component is retained. Each record `u16 x,u16 z,u8 angle`, little-endian, 5 bytes; angle maps 0–255 over pi. Roots are authored vegetation proxies, not individual surveyed plants or measured canopy height. Current physical terrain, root safety, existing real collision obstacles, actual water and protected launch constrain all placements. No trunk/collider or fake painted hedge line is introduced. Actual classified grass R/G/B is a visual material proxy, not physical surface authority.

Reproduce using `python tools/prepare_mapped_field_pattern.py assets/elevation/irish_mapped/classes.bin assets/irish_field_patchwork/` (NumPy, SciPy). Both compressed and raw files are digest-qualified at runtime:

| Asset | Compressed bytes | Compressed SHA256 | Raw SHA256 |
|---|---:|---|---|
| classes.bin | 12594 | 686dee0dd1688e40e8f82e554213e40095133925969e0a9f33f3d7f614f81e87 | 75982de1d07662b43898741adf34f34e400dde45f135969ea7ac619cfd9d73bc |
| hedge_roots.bin | 20052 | b62f06df9fd4a4674da9f674b8e6b003cbf10387d78dfed3d563586a821190bb | 9c86d2e08124859a768fedb16c0522ca0f6bd5dda88abb818121f769c789a48c |

Source class raster itself is a generalized 2m categorical resampling, not 2m observational precision; current rendered geometry still requires actual matched validation.
