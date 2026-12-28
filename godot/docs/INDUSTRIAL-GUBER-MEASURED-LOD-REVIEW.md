# Held Guber measured exterior runtime review

Source-only optional experiment, **OFF by default**, no Web support and no player UI. Exact main source base 6ec0c924093cedbd232500f708386eab801c0448. See docs/industrial-quarry-source-audit branch separately for actual 2m source registration, play-surface issues, and compact yard plan. The exact current industrial playable ground, old physical support, internal buildings, contact targets and route stay intact. _ground_box actual static support remains visibly represented; do not hide it.

## Actual independent horizon source

Official [swissALTIRegio](https://www.swisstopo.admin.ch/en/height-model-swissaltiregio), LV95 (EPSG2056), LN02 (EPSG5728). Actual two 10km XYZ archive tiles 2655-1184 and 2655-1194, 11,372,148 compressed bytes, each provider SHA256 and ZIP CRC validated. 2,000,000 valid posts, 431.71–2144.39m actual, true 10m spacing and exact source tile alignment. At shared actual 10m source centers previous 2022 2m DTM agrees to max0.005005m; no estimated vertical offset between these sources. At arbitrary 2m posts 10m resample abs median .227m / p95 1.352m / max11.432m; do not mistake interpolated terrain for new detail. Different provider update dates, no co-date claim. [Official terms](https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices).

Mandatory product credit from official product:
Bundesamt für Landestopografie swisstopo; Tarquini S., I. Isola, M. Favalli, A. Battistini, G. Dotta (2023). TINITALY, a digital elevation model of Italy with a 10 meters cell size (Version 1.1). Istituto Nazionale di Geofisica e Vulcanologia (INGV). https://doi.org/10.13127/tinitaly/1.1; DGM Österreich, geoland.at; DGM1, Bayerische Vermessungsverwaltung – www.geodaten.bayern.de; DGM1, Baden-Württemberg: LGL, www.lgl-bw.de, dl-de/by-2-0; RGEAlti, Institut National de l’information géographique et forestière, données originales téléchargées sur https://geoservices.ign.fr/rgealti#telechargement5m, mise à jour du juillet 2023.
The sampled footprint is Switzerland only; include complete product attribution as required. Original 2022 2m DTM + 2021 ortho credit Federal Office of Topography swisstopo.

## Geometry and rejection

Old synthetic perimeter blend rejected: required 126.56m authored correction, p95 slope66.7°. Replaced by 6×6km measured exterior LOD, 2m near/10m middle/20m far, 252,916 indexed vertices and 504,216 triangles. 416 exact old playable edges and 1200 outside perimeter edges only, zero unexpected open edges. 87,818 actual 2m samples, 133,999 actual 10m samples, 2,475 actual 2m↔10m edge blend samples; 28,208 authored near transition samples retained, **no invented outer horizon**. 2m↔10m taper only within 8m valid source edge, source blend triangle slope p95 41.41° / max53.96°, measured10m p95 41.40°. Existing qualified core patch and actual original old playable boundary exact. Current ground material still existing game material, no actual mapped vegetation/rock palette claim. The six fictional compact modules are explicitly on authored transition terrain, not actual building locations; max exact grade-matched support skirt .752m and no added collision.

## Isolated verification vs pending game render

Local Godot 4.8 headless isolated test used exact original IndustrialCourse formulas from inspected blob, not a pack-derived height stub. OFF and missing flag left existing visible physical support sentinel exactly unchanged; ON created 504,216 indexed visual triangles and six modules, all 416 shared edge samples checked against original formula, zero new colliders, visible support retained. The committed test uses the real IndustrialCourse callable and remains pending actual full project import.
Native review must run each A/B with matched camera/lighting and `--review-quarry-far-plane` if wide horizon required. The far-plane flag affects both arms equally on native only, independently from source activation; default 600m stays exact. Keep actual physical support envelope visible in both arms. Check current actual public UI launch + play collision separately; no headless source check implies actual gameplay acceptance.

External immutable development pack folder must include `quarry-measured-lod-vertices.f32`, `quarry-measured-lod-indices.u32`, `quarry-measured-lod-domain.u8`, `quarry-compact-yard-plan.json`; exact hashes embedded in code. No raw source or large data bundled in repo or public builds. Explicit flags:
```
godot --headless --path godot --script res://tests/industrial_quarry_preview_source_test.gd
godot --headless --path godot --script res://tests/industrial_quarry_preview_source_test.gd -- --review-quarry-source --review-quarry-compact-yard --quarry-preview-pack=/absolute/source-pack
```
Missing/tampered pack or partial flags return original exterior and no world mutation. No source download at runtime. For actual native manual review add these same flags to normal game; use `--review-quarry-far-plane` on BOTH arms. No public promotion until real matched render, GPU performance, and exact collision parity pass.

## Verified audit and source manifest (raw metadata)

```json
{
  "actual_10m_resample_edge_only": true,
  "actual_horizon_native_resolution_m": 10,
  "all_exact_old_boundary": true,
  "bounds_m": [
    -3000,
    -3000,
    3000,
    3000
  ],
  "domain_counts": {
    "1": 416,
    "2": 87818,
    "3": 28208,
    "4": 2475,
    "5": 133999
  },
  "domains": {
    "1": "exact old playable shared boundary",
    "2": "actual 2m source sampled rigidly",
    "3": "authored near transition retained",
    "4": "blend between actual 2m and 10m source at valid edge",
    "5": "actual 10m source, sampled at LOD grid"
  },
  "existing_measured_patch_bitwise_exact": true,
  "files": {
    "quarry-measured-lod-domain.u8": {
      "bytes": 252916,
      "sha256": "754bf6c9cd660c3d944cb1fd456cb94df7adac0a105deb82f65c607d678da1f0"
    },
    "quarry-measured-lod-indices.u32": {
      "bytes": 6050592,
      "sha256": "eeb8c50e501c71e2f559f1dfd35f7840cb2128101e91e53d0a39f534b8ad8214"
    },
    "quarry-measured-lod-vertices.f32": {
      "bytes": 6069984,
      "sha256": "02bc50098cf0288f6bcd47351ae05ed93d6de759df7f852ebd833ee364cc37c5"
    }
  },
  "no_authored_outer_horizon": true,
  "open_outer_edges": 1200,
  "open_playable_edges": 416,
  "render_far_lod_m": 20,
  "schema": "tire-chaos-guber-held-measured-lod-v1",
  "source_horizon_manifest_sha256": "28b2212811c047dba508815c7a666c5c7b3200a6d841e581deefaae56c76f8df",
  "source_only_nonplayable_until_external_opt_in": true,
  "triangle_count": 504216,
  "triangles_by_lod": {
    "10m_ring": 69736,
    "20m_ring": 160400,
    "2m_near": 274080
  },
  "two_m_source_edge_taper_m": 8,
  "unexpected_open_edges": 0,
  "vertex_count": 252916
}
{
  "actual_network_bytes_this_run": 11372148,
  "attribution": "Federal Office of Topography swisstopo; full product-specific credit list required",
  "byte_cap": 12000000,
  "elevation_datum": "LN02 EPSG5728",
  "files": [
    {
      "actual_sha256": "c48435e9616511aeb9f73410fbf533b0a16485e2f8123a5274ba2dda9b47e5f0",
      "archive_members": [
        {
          "crc": "c81aeec7",
          "filename": "2655_1184.xyz",
          "uncompressed_bytes": 24273802
        }
      ],
      "bytes": 5639443,
      "file": "swissaltiregio_2655-1184_2056_5728.xyz.zip",
      "item": "swissaltiregio_2655-1184",
      "projected_epsg": 2056,
      "provider_multihash_sha256": "1220C48435E9616511AEB9F73410FBF533B0A16485E2F8123A5274BA2DDA9B47E5F0",
      "source_catalog_sha256": "8f98b9b01162f945b865ffc72a39a489e044dcbc5f05d27cbfd5e619644f2792",
      "updated": "2026-06-22T05:30:32.993037Z",
      "url": "https://data.geo.admin.ch/ch.swisstopo.swissaltiregio/swissaltiregio_2655-1184/swissaltiregio_2655-1184_2056_5728.xyz.zip"
    },
    {
      "actual_sha256": "e662ca478a6bc516d01a40bfbc8baa98089ef99ec47a0b358abc7a5f2f363ce9",
      "archive_members": [
        {
          "crc": "8ff32102",
          "filename": "2655_1194.xyz",
          "uncompressed_bytes": 24488823
        }
      ],
      "bytes": 5732705,
      "file": "swissaltiregio_2655-1194_2056_5728.xyz.zip",
      "item": "swissaltiregio_2655-1194",
      "projected_epsg": 2056,
      "provider_multihash_sha256": "1220E662CA478A6BC516D01A40BFBC8BAA98089EF99EC47A0B358ABC7A5F2F363CE9",
      "source_catalog_sha256": "8f98b9b01162f945b865ffc72a39a489e044dcbc5f05d27cbfd5e619644f2792",
      "updated": "2026-06-22T05:30:33.302092Z",
      "url": "https://data.geo.admin.ch/ch.swisstopo.swissaltiregio/swissaltiregio_2655-1194/swissaltiregio_2655-1194_2056_5728.xyz.zip"
    }
  ],
  "license_terms": "https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices",
  "product_attribution": "https://www.swisstopo.admin.ch/en/height-model-swissaltiregio",
  "projected_epsg": 2056,
  "schema": "tire-chaos-guber-horizon-source-v1",
  "source_roles": "official 10m SwissALTIRegio XYZ height, no imagery",
  "verified_source_bytes": 11372148
}

```
