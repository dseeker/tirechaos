# Third-party art (CC0)

All the following artwork is from Poly Haven, whose asset license is [CC0](https://polyhaven.com/license). Downloaded from the provider's public asset API on December 25, 2026; source download bytes were verified against the provider's MD5 metadata. Artwork is redistributed under CC0, not relicensed under the project's MIT license.

| Local asset | Source | Use / changes |
|---|---|---|
| terrain/leafy_grass_* | [Leafy Grass](https://polyhaven.com/a/leafy_grass) — Charlotte Baglioni | 1K color, GL normal, roughness |
| terrain/grass_path_2_* | [Grass Path 2](https://polyhaven.com/a/grass_path_2) — Rob Tuytel | 1K maps |
| terrain/rock_ground_* | [Rock Ground](https://polyhaven.com/a/rock_ground) — Rob Tuytel | 1K maps |
| terrain/snow_02_* | [Snow 02](https://polyhaven.com/a/snow_02) — Rob Tuytel | 1K maps |
| terrain/rocks_ground_01_* | [Rocks Ground 01](https://polyhaven.com/a/rocks_ground_01) | 1K maps |
| models/pine.glb | [Pine Sapling Small](https://polyhaven.com/a/pine_sapling_small) — Rico Cilliers / Rob Tuytel | A variant, decimated to 10,000 faces; scaled in scene |
| models/boulder.glb | [Boulder 01](https://polyhaven.com/a/boulder_01) — Rico Cilliers | Rebuilt full 66,122-face geometry to eliminate holes from manual decimation; Godot generates mesh LODs |
| models/crate.glb | [Wooden Crate 02](https://polyhaven.com/a/wooden_crate_02) — James Ray Cock | Joined chest and lid, scaled to collision shape |
| models/barrel.glb | [Barrel 03](https://polyhaven.com/a/barrel_03) — Serhii Khromov | Optimized Blender GLB; Godot LODs |
| skies/kloppenheim_03_puresky.hdr | [Kloppenheim 03 (Pure Sky)](https://polyhaven.com/a/kloppenheim_03_puresky) | 1K HDRI |
| skies/snow_field_puresky.hdr | [Snow Field (Pure Sky)](https://polyhaven.com/a/snow_field_puresky) | 1K HDRI |
| skies/table_mountain_1_puresky.hdr | [Table Mountain 1 (Pure Sky)](https://polyhaven.com/a/table_mountain_1_puresky) — Greg Zaal / Jarod Guest | 1K HDRI |

The material and GLB optimizations were performed locally with Blender 4.3.2 and Godot 4.8. The runtime has no download dependency. Source GLTFs are obtainable from the linked asset pages. Godot extracts embedded textures on import; the retained extracted textures are generated derivatives of the same CC0 data. Terrain, tire shader, grass blades, outpost geometry, HUD and scene logic are original code.

## Living environment pass

Leafy Grass, Rock Ground and Grass Path 2 color, tangent-space normal and roughness maps were upgraded from 1024² to the provider's 2048² JPEG originals (all nine downloads checked against Poly Haven API MD5). [Grass Medium 02](https://polyhaven.com/a/grass_medium_02) contributes its CC0 2048² diffuse, GL normal and alpha atlas; procedural curved blade cards reuse these photographed maps in the wind shader. The bird meshes, wing joints and plumage shader are authored locally, not scanned animal models. The Bébas Neue display font is distributed under the SIL Open Font License, included next to the file in fonts/OFL.txt ([source](https://github.com/google/fonts/tree/main/ofl/bebasneue)).

- [Dairy Cow v2](https://tevy.dev/models/dairy-cow) — Tevy, CC0-1.0, LOD0, 24480 triangles, animated GLB. Original source SHA-256 `d2788dd56c326be88149bc1b08f15365e94c6a91f2f719c4c1bd981c4601f4bf`.

- [Mountain Hare v1](https://tevy.dev/models/mountain-hare) — Tevy, CC0-1.0, LOD0, 7000 triangles, animated GLB. Original source SHA-256 `acf4fda3777b4b7a7eb95c36e74f2d6e3e8ca5b38d30e549a6fc1fd06fff87bb`.

- [Pig v1](https://tevy.dev/models/pig) — Tevy, CC0-1.0, LOD0, 16000 triangles, animated GLB. Original source SHA-256 `38030debd73aab864eb458ac70b4add4de776b76db84a44e539f63a2f80985ae`.

- [Sheep v1](https://tevy.dev/models/sheep) — Tevy, CC0-1.0, LOD0, 20000 triangles, animated GLB. Original source SHA-256 `876dae14723dffdbd28e35479604d90724f54f730d8e9872823b52a98851228c`.

- [Roe Deer v1](https://tevy.dev/models/roe-deer) — Tevy, CC0-1.0, LOD0, 12400 triangles, animated GLB. Original source SHA-256 `f4feff979223fe7f24e666a9d8541600a3f65d15fb145eb68250d5f65b701136`.

Godot-compatible wildlife derivatives: meshoptimizer compression removed and positions dequantized via glTF Transform 4.5.1; Basis Universal 1.16.4 transcoded KTX2 maps to PNG (up to 1024 px), retaining original rig, material assignments, animations and proportions. No new license restriction.

## Real field audio
CC0 real-world wind, birds, alpine ambience, gravel, grass, snow, stream, wood, metal, stone, landings and splashes from [BigSoundBank](https://bigsoundbank.com/), processed at 44.1kHz for the game. See [field recording manifest](audio/field/SOURCES.md) for all source URLs and original hashes; hybrid synthesized rubber resonance remains original.

### Wildlife detail + articulated impact pass

- [Red Fox v1](https://tevy.dev/models/red-fox) — Tevy, CC0-1.0, LOD0, 11000 triangles, rig + idle/graze/trot/walk. Source SHA-256 `1eb74228b1669ef8a95dfc9d16fce22fb1bcad6c5df738583b33dfd6cfd2e304`.
- Retained original full 2048² color maps for dairy cow, pig, sheep, roe deer and red fox rather than the earlier 1024² downsample. Embedded PBR maps transcoded from the original BasisU KTX2 to PNG; meshes/skeletons/animations unchanged. Hare's original color map is 1024².
- Evaluated the [Vinish dairy cow](https://vinish.dev/free-3d-models/farm-animals) (CC BY 4.0, 60,435 tris, five clips). Its preview and actual GLB are a different stylized stocky silhouette and not a clear photoreal improvement; not redistributed or used. The existing Tevy cow has anatomically convincing landmarks and a consistent 29-bone rig. [Grab3D's Holstein cow](https://grab3d.com/models/animals/cow/) has a high-detail PBR static model but requires retopology/rigging and authored animation before use. For professional-level fidelity, a licensed photogrammetry-trained/artist-authored quadruped pack with anatomy/animation QA remains worthwhile. No paid assets acquired.

## Outdoor photorealism pass

- [Sunflowers (Pure Sky)](https://polyhaven.com/a/sunflowers_puresky) and [Kloppenheim 05 (Pure Sky)](https://polyhaven.com/a/kloppenheim_05_puresky), Poly Haven CC0, original 2048×1024 unclipped RGBE `.hdr` maps. The original source bytes were checked against the public API MD5. Measured direct solar peak at azimuth 216°, elevation 43.1° / 74.5° respectively; their directional light matches that source. The existing Table Mountain HDR has peak 229.2°/13°. The runtime clamps the direct solar disk in the diffuse radiance cubemap so it is not counted twice with the photometric direct sun.
- [Island Tree 02](https://polyhaven.com/a/island_tree_02), Poly Haven CC0: genuine textured windswept broadleaf tree; original glTF geometry and 1K PBR textures checked against the source MD5. Blender 4.3.2 optimization retained 16,404 complete leaf islands after deterministic sampling, then simplified foliage/trunk/branch surfaces to approximately 67k triangles. Combined three surfaces into a single model for instancing. Data remain CC0. No commercial subscription or AI-generated tree used.
- [Grass005](https://ambientcg.com/view?id=Grass005) and [Ground037](https://ambientcg.com/view?id=Ground037), ambientCG CC0: short-grass procedural PBR and damp ground material (color, GL normal, roughness, AO), original 1K JPEG maps. Official ZIPs verified by CRC; local SHA-256 for original ZIPs respectively `58a7fb7f32c44a86879483325b62781d04e0ab8f70b0f70ede36c8f1726f8a22` and `4e69db2b7251b1736fa70fe6fe4ab80d64bd220117dd5dd4c7caaead51c2574e`. They remain CC0. The terrain is multiscale physically shaded with these and existing 2K Poly Haven photoscan maps, not a single baked screenshot. Mipmaps are enabled for all new terrain maps; normal maps are imported as non-color normal data.

Daylight visual correction: the same CC0 Island Tree 02 source has been re-optimized with 24,690 complete disconnected leaf islands retained (up from 16,404), each enlarged by a modest factor of 1.28 to preserve natural canopy coverage at game distance; total optimized trunk/branch/leaf geometry is approximately 87k faces and runtime LOD remains enabled. All source PBR maps are unchanged; no new model license.

Mip-safe leaf atlas derivatives (`assets/models/windswept_leaf_padded_{color,normal,orm}.png`): 264,542 valid source leaf texels are copied unchanged in each map; 784,034 black-background/padding texels are filled with the nearest corresponding valid source texel via Euclidean distance transform. This prevents black atlas bleed and mismatched normal-map padding in distant mipmaps. Leaf silhouette remains defined by actual geometry; only padding is altered. Original Island Tree 02 CC0 PBR maps remain available, and these derivatives are CC0.

## Regional Alps / Caldera art pass

- Poly Haven CC0 [Marble Cliff 03](https://polyhaven.com/a/marble_cliff_03), [Rock Ground 02](https://polyhaven.com/a/rock_ground_02), [Snow 02](https://polyhaven.com/a/snow_02) (upgrade existing set to 2K), [Snow 03](https://polyhaven.com/a/snow_03): original 2048² JPEG albedo, GL normal and roughness maps. Each download verified against the provider's MD5. These photographic materials provide regional limestone-like strata, scree, fresh powder and muddy snow; not claims of geographically identical rock formations. All maps use correct mipmaps and linear normal/data sampling.
- ambientCG CC0 [Rock041](https://ambientcg.com/view?id=Rock041) (surface photogrammetry), [Rock037](https://ambientcg.com/view?id=Rock037) (procedural dark cliff PBR), [Ice002](https://ambientcg.com/view?id=Ice002) (procedural cracked lake-ice PBR). Authentic licensed provider assets, not AI mockups; the latter two are not claimed as photoscans. Original 1K JPG packages were CRC verified and SHA-256 respectively `e47df5417abdd72456b86c95d948222e4b5c8116ef6698f2735503e9b61932e3`, `abdd6ae6fb5071ead5f230774a40ab77540635e33120ea10b83f92cd01bc26e4`, `acd7a8716588600efac0eff1380a9302975adc112fd25b464974a5880fdfce85`. Albedo/normal/roughness (+AO for the rock sets) used only where appropriate. Rock colors and ice tint are artistic regional adjustments, with source texture detail retained.
- Poly Haven CC0 skies [Snow Field 2 (Pure Sky)](https://polyhaven.com/a/snow_field_2_puresky) (Highland diffuse overcast), [Kloppenheim 03 (Pure Sky)](https://polyhaven.com/a/kloppenheim_03_puresky) (Dolomite updated 2K), [Kloofendal 48d Partly Cloudy (Pure Sky)](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky) (Swiss), [Kloofendal 43d Clear (Pure Sky)](https://polyhaven.com/a/kloofendal_43d_clear_puresky) (Everest): original 2048×1024 HDR, source MD5 verified. Measured luminance maxima respectively azimuth/elevation 221.8°/7.6° (broad opening; no bright direct sun disk), 216°/58.7°, 214.1°/48.0°, and 216°/43.1°. No photograph depicts the named game mountain; these are actual pure sky lighting references.
- [Fir Sapling Medium](https://polyhaven.com/a/fir_sapling_medium), Poly Haven CC0: selected source variant B (~7.7m real-scale conifer), actual three source surfaces, MD5-verified original GLTF and textures. Blender optimization retained 35,941 complete disconnected twig/needle islands out of 43,852 (silhouette enlargement factor 1.17); output ~49k faces, with runtime LOD. Nearest-value atlas padding preserves all 262,371 valid photographed texels in each color/normal/ORM map and fills only black padding (786,205 texels); original map interior is unchanged. The full model uses opaque needle geometry rather than alpha blending black padding.
- [Mountainside](https://polyhaven.com/a/mountainside), Poly Haven CC0: 1K textures and genuine scanned outcrop source, MD5 checked. Blender decimation to ~33.8k faces; rock palette is region adjusted and strictly render-only beyond physical map boundaries. All four alpine/volcanic landscapes use 12 outcrops outside traversable geometry. Source art remains CC0.

## Irish Meadows wildlife polish
- [Hooded Crow](https://tevy.dev/models/hooded-crow) — Tevy, CC0 1.0, LOD0, skinned model and original fly clip. Source GLB SHA-256 `e675818525947cde35bbabaa5bfaeb037d84d5c8b11f8db2134cbd798a5f0cab`. Meshoptimizer compression removed and positions dequantized via glTF Transform 4.5.1. BasisU decoded embedded KTX2 to level-zero BC7 PNG maps (1024² color, 512² normal, 256² roughness); source mesh and skeletal clip unchanged. Model used in Irish/Highland corvid flocks, actual source scale and body-center offset; existing raptor shape remains a procedural fallback in alpine regions. No new license restriction.
- Four additional CC0 real-world wildlife recordings are documented in [field audio sources](audio/field/SOURCES.md).

### Copernicus topographic reference fields

The Wicklow / Alpine / Himalayan `elevation/*_reference.tres` fields are adapted from public Copernicus GLO-30 COG tiles (accessed 2026-12-25 from https://registry.opendata.aws/copernicus-dem/). These are a digital *surface* model, not lidar bare-earth survey. Raw satellite tiles are not bundled. The deterministic converter `tools/prepare_elevation_reference.py` records exact source URLs and SHA-256, field dimensions, center coordinates, azimuth and horizontal scale in `elevation/reference-manifest.json`. The source permits adaptation and redistribution free of charge under its attribution and liability notice terms (https://documentation.dataspace.copernicus.eu/APIs/SentinelHub/Data/DEM/resources/license/License-COPDEM-30.pdf).

Produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved.

The organisations in charge of the Copernicus programme by law or by delegation do not incur any liability for any use of the Copernicus WorldDEM-30.
## Irish farm structure pass
- Poly Haven CC0 [Rock Moss Set 01](https://polyhaven.com/a/rock_moss_set_01)
  (Kless Gyzen): six real photogrammetric moss/weathered stone shapes.
  Official 2K GLTF MD5 `c45cebb55c848a11233126f691557ca0`, original BIN
  `207a51c9f56d34732e9814bbf9cc07b1`. Source 2K albedo, GL normal and
  roughness MD5 respectively `d3e1292c9e34bd6b4a236698a1b41290`,
  `88be6d9cf2927a09182e2bfccc9b8b56`, `f7b3045b503fbde038598f8586ac25ef`.
  Blender 4.3.2 decimated the six scan meshes to 11,397 total triangles
  (about 1.9k each) and normalized each independent mesh to centered
  unit bounds; preserved its scanned UVs and PBR textures. Runtime piles
  and wall caps use genuine scan variants, varied dimensions and
  individually derived convex hulls. Output `farm_wall_stones.glb`
  and imported maps remain CC0.
- Poly Haven CC0 [Weathered Planks](https://polyhaven.com/a/weathered_planks)
  real aged timber PBR 2048² JPEG albedo, GL normal and roughness maps,
  official MD5 `dd5f91445812117d216ed962c2607b7d`,
  `db8ad9ad21c8de018e009f9c27c2a63d`,
  `8aa6ccbfa605d3d91fae804a7a441db5`. Applied to original real chamfered
  board and rafter geometry with length-aligned UVs, not an image plane.
  Corrugated pitched steel roof is original modeled geometry plus original
  patina shader. Existing barrel scan's licensed PBR texture maps are
  reused on curved fragments. No paid asset or AI-generated prop used.
## Hero tire PBR (Irish Meadows polish)

tires/tire_scan_color.jpg, tires/tire_scan_normal.png,
tires/tire_scan_arm.jpg and tires/tire_tread_height.png are reprojected
derivatives of [Old Tyre](https://polyhaven.com/a/old_tyre) — MP, Poly Haven
CC0. The source 2K GLTF, mesh buffer and JPG maps were obtained via the provider
API and verified against published MD5:

| Source file | MD5 |
|---|---|
| old_tyre_2k.gltf | a32316312ea33bb85d668ea2e6872ef3 |
| old_tyre.bin | e29bd9703ad64da8883d8389b0cfb797 |
| old_tyre_diff_2k.jpg | d8ce2ae13fba7a55f9a7773ff3fc2b16 |
| old_tyre_nor_gl_2k.jpg | 7136939bf732cdbb192d7dd0f5470703 |
| old_tyre_arm_2k.jpg | a0a5c2bc4d35ff510c1a9f460651693c |

The original scan UVs are rasterized onto continuous angle × across/radial
material coordinates, including tangent-space normal orientation correction.
Color/normal/AO-roughness tiles have duplicated edge padding for mipmaps.
The crown normal gradients are integrated into a bounded tread relief map.
Additional unpainted fictional 'TIRE CHAOS / RADIAL TUBELESS' raised markings
are locally generated from the existing OFL Bebas Neue font; scan's natural
wear, molded patterns and size markings remain. The hero mesh itself is
original watertight code, not the imported scan mesh; it preserves the hollow
carcass and separate rigid Jolt collider. No download is needed at runtime.
Source rebake scripts: tools/reproject_tire_scan.py (local source folder) and
tools/pack_tire_scan.py (local projected maps to output atlas destination).

The desktop grass pass derives a cropped, nearest-valid-texel-padded albedo and normal from the existing CC0 [Grass Medium 02](https://polyhaven.com/a/grass_medium_02) scan. `tools/author_desktop_grass.py` reproduces these two mipmapped assets; the browser retains the original atlas and shader.
## Irish natural surface pass (next-gen)
See [Irish surface source manifest](irish_surface/README.md) for all seven CC0
Poly Haven sources, original MD5 metadata and exact derivative operations.
15 original real-scale grass, seed-head, dandelion and paired-leaf herb
variants replace repeated procedural nine-blade tufts. The shader uses
photographed color, GL normals, AO/roughness and actual alpha silhouettes,
preserves source metric texture dimensions and uses mip-safe atlas padding.
Ground vegetation is render-only and bends with real tire motion; reachable
scanned stones/trunks now use corresponding physical shapes.

### True-scale Everest prototype source elevation

`elevation/everest/everest_dem_30m.tres`: actual 2021 Copernicus public GLO-30 N27/E086 and N28/E086 stitched COG satellite surface model, source URLs/checksums and 1:1 local conversion in `elevation/everest/everest_manifest.json`, offline converter `tools/prepare_everest_full_scale.py`. No vertical exaggeration or horizontal compression; 30m sampled macro terrain, not precise rock detail.

Produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved.

The organisations in charge of the Copernicus programme by law or by delegation do not incur any liability for any use of the Copernicus WorldDEM-30.

Source: https://registry.opendata.aws/copernicus-dem/ (accessed 2026-12-25); license: https://documentation.dataspace.copernicus.eu/APIs/SentinelHub/Data/DEM/resources/license/License-COPDEM-30.pdf. The derived relief figure is in `benchmarks/descent/everest-full-scale/`.

The mode hub illustration tiles are cropped, small WebP encodings of actual Godot viewport capture frames, with source-capture IDs and checksums recorded in `mode_hub/provenance.json`. The Career hero is a deliberately posed native Forward+ offline product/scene render of the existing Everest DEM and actual generated CareerTireArt tractor mesh, not a live gameplay screenshot or player unlock claim. See `mode_hub/README.md`. No external or synthesized concept art is used.

## Radial Caldera natural rock material pass (CC0)
- [Dark Rock](https://polyhaven.com/a/dark_rock), Amal Kumar, natural fractured dark
  rock photographed PBR material, not a claim of literal volcanic basalt. Source
  API reports 2421.20mm × 2421.20mm. Original 2048² JPEG color, GL normal,
  roughness and AO downloaded from the public provider API and checked against
  provider MD5: color `980167324d1d407197227619a80cfb71`, GL normal
  `498cbe6f8ba1a5e08c3ea2f0ace3843c`, roughness
  `375269be32375407880ab60ac0154ea5`, AO `4b177914921e1330f99ca37dc1de4510`.
  Local filenames `terrain/caldera_dark_rock_*.jpg`.
- Existing documented CC0 [Rock Ground](https://polyhaven.com/a/rock_ground)
  (1.5m scan) and [Rocks Ground 01](https://polyhaven.com/a/rocks_ground_01)
  (2m scan), Rob Tuytel, provide compact weathered grains and angular talus
  in an authored charcoal/oxide volcanic palette. No additional downloads.
  Their real-world near material scale is preserved. Distant cliff color
  uses separate rotated and enlarged macro samples rather than repeating
  the near periodic strata. Native AO uses the new exact rock AO map; ground
  AO is neutral when no corresponding source AO map is available.
- Existing legacy volcanic files retained unmodified for the axial stage.
  This radial pass uses the explicitly documented natural CC0 materials only.

## Industrial yard photographic PBR pass (CC0)
- [Damaged Concrete Floor](https://polyhaven.com/a/damaged_concrete_floor), Rob Tuytel: 4.5 × 4.5 m photographed concrete, original provider 2K JPEG albedo, GL normals and linear AO/rough/metal packed ARM. Actual cracks, chipped slab surface and fine grain.
- [Rusty Metal 03](https://polyhaven.com/a/rusty_metal_03), Amal Kumar: 1.35 × 1.35 m yellow-painted weathered metal, original 1K JPEG albedo, GL normals and ARM.
- [Rusty Iron](https://polyhaven.com/a/rusty_iron), Amal Kumar: approximately 1.4955 × 1.4955 m worn oxidized iron, original 1K JPEG albedo, GL normals and ARM. Shared physical-scale triplanar material for structural work, fasteners, containers and industrial hardware.
- Exact provider URLs, byte sizes, MD5 values, original dimensions and authors are recorded in `industrial/SOURCES.json`. All nine actual downloads verified before import. Existing documented CC0 Rock Ground and Kloofendal 48d HDR panorama reused without duplicating assets.

### Swiss valley architecture and forest (v0.4 development)
Original fictional alpine chalet/church meshes authored to preserve the existing game's 80 exact structure foundations and collision hulls, not scanned or mapped actual real buildings. New small PBR material inputs from official Poly Haven CC0 assets [Roof Slates 03](https://polyhaven.com/a/roof_slates_03), [Roof Tiles](https://polyhaven.com/a/roof_tiles), [White Plaster Rough 01](https://polyhaven.com/a/white_plaster_rough_01), [Stone Wall](https://polyhaven.com/a/stone_wall). Twelve unchanged 1K JPG diffuse/GL-normal/roughness files, 8,281,374 bytes, official API MD5 and byte size verified; per-file SHA256/source URLs in [manifest](terrain/alpine_architecture/SOURCES.json), reproducible via tools/prepare_swiss_architecture_textures.py. Same existing credited farm wood scan for timber; same licensed Fir Sapling Medium variant B and Grass Medium 02 assets for actual bounded near/mid conifer and low alpine meadow. Original colliders retained; minor facade trim/shutters are visual only.

### Mature Swiss spruce (development)
Official [Tevy Norway Spruce](https://tevy.dev/models/norway-spruce), CC0 1.0, pinned v1 dated 2026-10-26, mature original ~20.59m height. Official pinned source LOD1 and LOD2 (14,282 / 2,520 triangles) imported after exact local glTF Transform4.5.1 Meshopt0.25 decode/dequantize and Three.js r180 Basis Universal RGBA32 KTX2 decode; alpha retained and invisible alpha-zero RGB padded to nearest source color only. No fictional scan claim; originally authored mature natural tree asset. Exact source and converted SHA256, source URLs, image data and original alpha coverage in [SOURCES.json](models/mature_spruce/SOURCES.json); no unlicensed content. Reproducible conversion script needs official packages and Basis WASM as documented in its manifest. Original source geometry/materials preserved, except compatible format conversion; explicit runtime alpha scissor and mip coverage for foliage.

### Mature regional woodland (development)
- **Mature upland birch and pine** — [Silver Birch](https://tevy.dev/models/silver-birch) and [Scots Pine](https://tevy.dev/models/scots-pine), Tevy v1, CC0 1.0, official source LOD1/2 and original KTX2 texture data decoded via glTF Transform and Basis Universal; exact source and derivative SHA-256, license and data provenance in `models/upland_mature/*/SOURCES.json`. Mesh source intact; padding only transparent source atlas RGB. Runtime physical trunk source geometry retains exact parent node transforms.

### Optional Alpine village weathered surfaces
- Poly Haven CC0 [Weathered Plank Siding](https://polyhaven.com/a/weathered_plank_siding), actual original 1K JPG diffuse, GL-normal and roughness photographs, and [Grassy Cobblestone](https://polyhaven.com/a/grassy_cobblestone), actual stone/moss paving scan with the same maps. Exact original URLs, official size+MD5 and computed SHA256 recorded in `assets/terrain/swiss_village_realist/SOURCES.json`. These support original fictional Swiss architecture within its existing physical hulls and visual-only terrain-conforming footpath aprons.

- **Regional ground ecological geometry** — original Poly Haven CC0 Grass Medium 01/02 source reused, deterministic complete source blade island geometry-only LODs. [Tevy Heather Clump](https://tevy.dev/models/heather-clump) and [Bracken Fern](https://tevy.dev/models/bracken-fern), official pinned v1 CC0 source LOD1/2 and original KTX2 textures decoded with glTF Transform/Basis Universal; exact source and derivative hashes in `models/upland_ground/*/SOURCES.json`. Original mesh geometry and source atlas alpha intact, transparent RGB edge padding only for botanical sources.

### Schlern/Petz optional survey art
- Provincia Autonoma di Bolzano, 2023 RGB/CIR orthophotos, CC BY 4.0; modified into survey-aligned gameplay macro-color/habitat probabilities. Official WFS Geologic Unit and ForestTypes classifications are CC0. See `assets/elevation/dolomite_survey_art/NOTICE.md` and `art_manifest.json` for attribution, URLs, source hashes and derivation limits.

- Official Provincia Autonoma di Bolzano 2023 native20cm RGB orthophoto Petz and Santner landmark patches, CC BY4.0; exact WMTS tile mosaics and local luminance highpass derivatives used as bounded geographic material detail (not actual vertical-face geometry). `assets/elevation/dolomite_survey_native_ortho/NOTICE.md` and `schlern_ortho_20cm.json`.

- Optional whole 5.12km Schlern aerial atlas: Autonomous Province of Bolzano Ortofoto 2023 official WMS, 1.25m rendered output, CC BY 4.0; exact coordinates, attribution and raw source hashes in [NOTICE](elevation/dolomite_survey_whole_ortho/NOTICE.md). No source heights inferred.
- Optional directional Schlern wall materials: genuine ambientCG Rock038 and Rock045 scanned PBR, CC0; [source and packing notice](elevation/dolomite_survey_wall/NOTICE.md). Artistic material analogy only, no elevation changes.

- Optional mapped Schlern plateau: official South Tyrol INSPIRE actual CC0 building footprint sources, authored facades using existing CC0 alpine architecture scans; [source notice](elevation/dolomite_survey_settlement/NOTICE.md). Separate mapped path centerlines are OpenStreetMap ODbL data, see [attribution and derivation notice](elevation/dolomite_survey_trails_osm/NOTICE.md).

### Industrial photo-reference steel and raw timber correction (development opt-in)

- Poly Haven CC0 [Galvanized Sheet Metal](https://polyhaven.com/a/galvanized_sheet_metal) (Amal Kumar, measured 0.870457 m), [Rusty Metal Sheet](https://polyhaven.com/a/rusty_metal_sheet) (Amal Kumar, measured 2 m), [Raw Plank Wall](https://polyhaven.com/a/raw_plank_wall) (Dimitrios Savva, measured 1.87 m). Original 1K JPG diffuse / GL normal / ARM (steel), diffuse / GL normal / roughness (wood), verified against the official API byte size and MD5; full hashes and exact source URLs in `industrial/SOURCES.json`. True neutral grey galvanization and blue-grey rust patina replace the visibly inappropriate yellow-painted metal used in the first actual native warehouse candidate; warmer light raw timber replaces overly dark aged board material on actual pallet geometry. No reference photograph is packed.
### Optional genuine Highland / Glen Coe vicinity terrain pilot
Measured Scottish Public Sector LiDAR Phase I DTM source, Scottish Government, SEPA and Scottish Water collaborative commissioning, March 2011–May 2012. Contains public sector information licensed under the [Open Government Licence v3](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/). [Official open data registry](https://registry.opendata.aws/scottish-lidar/), [source GeoTIFF NN15](https://srsp-open-data.s3.amazonaws.com/lidar/phase-1/dtm/27700/gridded/NN15_1M_DTM_PHASE1.tif). All 8,886,361 exact original Float32 measured posts in a validated no-holes cropped 2981² rectangle, original nominal 1m (actual .9999944m) pixel-center spacing in EPSG:27700; no resampling, no synthetic elevation, no NoData fill. Exact raw/crop/runtime source hashes, crop window and attribution in `elevation/highland_survey/NOTICE.md` and `manifest.json`. The chosen high shoulder and game prop positions are authored gameplay, not surveyed structures or a claim to a verified named summit.

- Highland measured survey habitat: Poly Haven **Mossy Rock** and **Brown Mud Rocks 01**, Rob Tuytel, CC0, original 2K photographic diffuse/normal/ARM scans. Exact official API sizes and MD5s in `terrain/highland_survey/SOURCES.json`. Habitat masks derived from measured topography and authored ecological probabilities (not actual mapped flora or satellite photography).
- Optional geographic Highland exterior: actual [Ordnance Survey Terrain 50](https://www.ordnancesurvey.co.uk/products/os-terrain-50) July 2026 nine tiles; contains OS data © Crown copyright and database right 2026, Open Government Licence v3. Full file checksums and EPSG:27700 / vertical EPSG:5701 provenance in `elevation/highland_survey_exterior/manifest.json`. Geometry is render-only and does not change the original LiDAR physical map.

### Optional real geographic Schlern exterior

- Official [TINITALY 1.1](https://doi.org/10.13127/tinitaly/1.1) INGV 10 m terrain product, CC BY 4.0, used through numeric official WCS resampling at 20 m and 80 m; genuine Copernicus GLO30 data fill actual national coverage gaps. Original dimensions, hashes, full attribution and license notices are preserved in [source notice](elevation/dolomite_geographic_horizon/NOTICE.md). Render-only; no changes to physical terrain.

- Optional geographic skyline mapped landcover: ESA WorldCover 2021 v200 CC BY 4.0, contains modified Copernicus Sentinel data (2021) processed by ESA WorldCover consortium. Exact source data and derivation in [notice](elevation/dolomite_geographic_horizon/NOTICE.md).

### Optional true-scale Swiss geographic aerial macro color

- Federal Office of Topography SWISSIMAGE orthophotomosaic 2022, 2 m RGB Cloud Optimized GeoTIFF product. **©swisstopo**. Open government data; see [swisstopo OGD terms](https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices). All 121 official tile downloads verified against published SHA-256 STAC checksums, mosaicked to exactly the existing Swiss world LV95 extent and area-averaged to 5m/10m desktop and Compatibility texture samples. The photograph contains real photographed illumination and is used only for bounded visual-only macro color, retaining the existing seasonal materials, local PBR scans and all tested geometry/collision. See [derivation notice](elevation/swiss/photo/NOTICE.md), source manifest in that directory, and prepare_swiss_orthophoto.py to reproduce from official tiles.

## Photographic ground and target detail (Last Light-inspired desktop lookdev)

Five new real Poly Haven CC0 model sources: [Rock 09](https://polyhaven.com/a/rock_09),
[Rock Moss Set 02](https://polyhaven.com/a/rock_moss_set_02), [Tree Stump 01](https://polyhaven.com/a/tree_stump_01),
[Dry Branches Medium 01](https://polyhaven.com/a/dry_branches_medium_01), and
[Dead Tree Trunk](https://polyhaven.com/a/dead_tree_trunk). Full author credit,
asset page, pinned public API file URL, exact source file MD5/size and derivative
SHA-256 are in [photogrammetry_detail/SOURCE-MANIFEST.json](models/photogrammetry_detail/SOURCE-MANIFEST.json).
All geometry and texture derivatives remain [CC0](https://polyhaven.com/license),
not newly authored photogrammetry nor a claim of geographic rock/wood identity.
Thirteen genuine source variants have explicitly budgeted near/far geometry and
the provider's exact 1K color, GL normal and roughness/ARM JPEG bytes embedded
once per GLB. The existing original terrain data, score and target identity are
unchanged. Runtime support is desktop-only and explicitly opt-in while the
environment-wide lookdev acceptance is pending. Web exports exclude these
desktop experimental resources.

## UI symbol fallback (SIL OFL 1.1)

The tiny local `fonts/UI-Arrows.ttf` and `fonts/UI-Symbols.ttf` are renamed, subset derivatives of [Noto Sans Symbols](https://github.com/google/fonts/tree/d50d12f162efc7bde4ce60f64b03949c56c9f317/ofl/notosanssymbols) and [Noto Sans Symbols 2](https://github.com/google/fonts/tree/d50d12f162efc7bde4ce60f64b03949c56c9f317/ofl/notosanssymbols2), copyright 2022 The Noto Project Authors. OFL retained in `fonts/OFL-UI-SYMBOLS.txt`, also copied into desktop/Web distributables. Original source SHA-256: f7e7e04b4a24b6c78893d50cbfd2b2f6cae49617ab047bfef668d252adb128f7 / 7d5fb73b7ca67a6798101741f5d280a3d016a56a197afcd4199dbb57b4b82a21. Local derived SHA-256: ca8cfdf2e79275d30bd18649386012017c68fdc45fdfcdfc71d0a0137085fd58 / 5bb1afdbbc180477852216ecddc8cdc54384acdc333b63a7287f5b52d6e68553. FontTools instanced the first at weight 400 and subset 4 arrows and 7 UI symbols; no external font services or system font dependency.

## Career tire source material and studio review

Actual CC0 photographed rubber detail proxies from Ev292 (Ural bicycle) and pixel2013 (weathered tire block), and genuine original Poly Haven [Studio Small 09](https://polyhaven.com/a/studio_small_09) (Sergej Majboroda, CC0) unclipped 1k HDR. Original source URLs, licenses, exact hashes, photo crop and source-vs-inferred limitations in [career tire source notice](career_tires/source_art/NOTICE.md). The studio source is an actual softbox environment; no external manufacturer imagery is bundled. The individually authored tread/sidewall geometry and masks remain original, use source-linked nominal physical dimensions, and are not represented as fifteen actual photogrammetric scans.

Two separately attributed, uncalibrated grayscale rubber microdetail proxies: [Wheelbarrow tyre.JPG](https://commons.wikimedia.org/wiki/File:Wheelbarrow_tyre.JPG) by TheOminousDonut ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)), and [Don't Tread On Me.](https://commons.wikimedia.org/wiki/File:Don't_Tread_On_Me._(148411352).jpg) by Scott Robinson (Clearly Ambiguous), [CC BY 2.0](https://creativecommons.org/licenses/by/2.0/). The original license and source-specific changes, exact hashes and crop coordinates are preserved in [source notice](career_tires/source_art/NOTICE.md); derivatives remain separately attributed and are not calibrated scanned PBR or public-domain assets.

- **Actual independent road tire rubber crown details (mini car and performance car only):** Vishal Jain, Vaishnavi Chaudhary, Aryan Panwar, Raziya Khan, Mohini Singh, *Annotated Tyre Image Dataset for Machine Learning-Based Life Prediction*, Mendeley Data V2 (2025), https://doi.org/10.17632/dfzbm2ktss.2, CC BY 4.0. Two unbranded original, source-verified low-mileage tire rubber crops produce bounded deglared monochrome crown detail only; no exact make/size identity, calibrated PBR, measured depth or source tread geometry claim. See `career_tires/source_art/road_tread/NOTICE.md` and `source-provenance.json`.

- **Actual motorcycle tread geometry source only:** Artec Group / Artec 3D, [Motorcycle wheel HD](https://www.artec3d.com/3d-models/motorcycle-wheel-hd), provider page CC BY4.0, original embedded notice CC BY3.0. Geometry-only measured relative tread adapted with explicit authored fallback and original nominal game depth; no source color/PBR or absolute calibration. See [notice](career_tires/source_art/artec_motorcycle/NOTICE.md).

- **Actual heavy-truck exterior sidewall detail only:** U.S. Air Force Senior Airman Zachary Jakel, [POL fuels the fight!](https://www.dvidshub.net/image/9515336/pol-fuels-fight), official government-duty photograph public domain in the United States. Unbranded actual crop, bounded medium-scale luminance derivative only; no source brand, PBR, measured depth or geometry. See [notice](career_tires/source_art/heavy_truck/NOTICE.md).


### Future opt-in bicycle material photographs

Child: [Ban sepeda anak](https://commons.wikimedia.org/wiki/File:Ban_sepeda_anak.jpg), Rifkymoch, [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). Adult touring: [Schwalbe Marathon 47-559](https://commons.wikimedia.org/wiki/File:Schwalbe_Marathon_47-559.jpg), Vogler, [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). Independently licensed derived image luminance only, cropped and resampled; no PBR or measured geometry inference. Full [bicycle asset notice](career_tires/source_art/bike_v1/NOTICE.md).


### Future opt-in industrial pneumatic rubber photographs

Forklift: [375th Logistics Readiness Squadron](https://www.dvidshub.net/image/1748418/375th-logistics-readiness-squadron), U.S. Air Force Airman 1st Class Erica Fowler, official duty [public domain in the US](https://www.dvidshub.net/about/copyright). Skid steer: [Bobcat S770](https://commons.wikimedia.org/wiki/File:BobcatS770SkidSteerLoader.jpg), Raysonho @ Open Grid Scheduler / Grid Engine, [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Independently attributed derived image luminance only, cropped and resampled; no PBR or measured geometry inference. Full [industrial asset notice](career_tires/source_art/industrial_v1/NOTICE.md).


### Future opt-in SUV/loader rubber photographs

SUV: [CEAT CrossDrive AT Tyres](https://commons.wikimedia.org/wiki/File:CEAT_CrossDrive_AT_Tyres.jpg), Ceat-Limited, [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). Loader: [Caterpillar 950K Wheel Loader](https://commons.wikimedia.org/wiki/File:Caterpillar_950k_Wheel_Loader.jpg), Matthew T Rader, MatthewTRader.com, [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). Independent derived image luminance only, cropped and resampled; no PBR or measured geometry inference. Full [SUV/loader asset notice](career_tires/source_art/loader_suv_v1/NOTICE.md).

- **Original wheelbarrow and tractor authored visual shape review:** class-specific utility ribs and agricultural diagonal lug atlas, existing licensed wheelbarrow and tractor photo residuals retained exactly; no new external source, measured mold or photo-derived PBR. See [notice](career_tires/source_art/farm_v1/NOTICE.md).

- **Three giant tire observed source photo derivatives:** separate TaurusEmerald monster tire (CC BY-SA 4.0), MINING.com actual equipment haul tire (CC BY 2.0), Michael Movchin actual large haul tire (CC BY-SA 3.0). Exact attribution, licenses, original and derivative hashes and source limitations in [giant source notices](career_tires/source_art/giant_v3/NOTICE.md) and source-provenance.json. These separate image assets retain the cited licenses and are not licensed as game code. No logos retained. Authored meridian shape and existing simulation remain independent.

For redistribution of the three adapted tire source image files (including exported games), keep these exact direct attributions and license links: TaurusEmerald, [BKT Monster Truck Tire](https://commons.wikimedia.org/wiki/File:BKT_Monster_Truck_Tire.jpg), [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/); MINING.com, [Caterpillar Tinaja Hills Demonstration & Learning Center](https://commons.wikimedia.org/wiki/File:Caterpillar_Tinaja_Hills_Demonstration_%26_Learning_Center_(21998671164).jpg), [CC BY 2.0](https://creativecommons.org/licenses/by/2.0/); Michael Movchin, [BAUMA13 1156.JPG](https://commons.wikimedia.org/wiki/File:BAUMA13_1156.JPG), [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/). Modifications: rubber-only crop, EXIF orientation, linear luminance band-pass, bounded contrast, mirrored tile and data resize. Each derivative remains under its source license; the independently authored compact tread geometry is original game art, not derived photo or protected manufacturer mould. No endorsement.

- **Opt-in legacy restoration for the earlier four tire source cases:** the original 6ec released authored atlas and native stock/livery PNGs remain at their original default paths; the exact previously reviewed motorcycle row atlas and twelve genuine native capture cards are relocated to the independent opt-in paths in `career_tires/source_art/artec_motorcycle/observed_career_tread.png` and `career_tires/garage/individual_source/`. No original source licensing or capture provenance is changed. See [review](../docs/TIRE-INDIVIDUAL-REVERSIBLE-SOURCES.md).

