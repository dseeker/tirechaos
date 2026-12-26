# Optional full Swiss measured survey detail

**©swisstopo — Federal Office of Topography swisstopo.**

Same original pinned 144 SwissALTI3D 2023 native 2 m COGs in the existing Swiss source list. Horizontal EPSG:2056 Swiss LV95; vertical EPSG:5728 LN02 orthometric meters. [Official open geodata terms](https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices) allow redistribution, processing and commercial use with mandatory attribution. No synthetic source heights.

The existing 42 measured residual pilot chunks in ../detail stay unchanged. Optional full desktop archive contains only 214 additional verified 640m chunks (321² 2m source-aligned posts per chunk), with signed little-endian centimeter residuals to the existing measured 10m DTM triangles and zlib DEFLATE. Complete manifest is generated last after verifying each original COG hash, pilot raw/packed hashes, all source post coverage, and 480 shared chunk boundaries. Until the complete manifest and 214 files are present, runtime explicitly stays on the pilot. Web exports exclude this folder.

Reproduce from exact existing 10m source posts (the extraction helper emits the already-pinned resource bytes; generator checks their SHA):
```sh
godot --headless --path godot --script res://tools/export_swiss_source_posts.gd -- --out=/tmp/swiss_10m_posts.f32
/usr/bin/python3 godot/tools/prepare_swiss_full_2m_detail.py --base-posts /tmp/swiss_10m_posts.f32 --cache /tmp/swiss-full-source --out godot/assets/elevation/swiss/detail_full
```

Desktop opt-in: `--swiss-survey-detail --swiss-survey-detail-full` or `--v04-world-preview --swiss-survey-detail-full`; source only does not imply actual terrain resolution. Where active, existing near 3×3 160m microtile ring plus predictive tile, 8m feather, authored-pond preservation, and exact matching render/physical mesh rules remain unchanged. No promise of a full-map resident 2m mesh.

## Actual complete generation

All 144 source files (162,769,384 bytes) matched the provider SHA-256 manifest. All 256 source chunks and 26,224,641 unique aligned 2m posts were valid; 480 shared boundaries were bit-identical before packing and had zero quantized residual mismatch. All 42 pilot raw residual hashes reproduced exactly; existing compressed bytes were reused without modification. The 214 additional compressed files total 25,993,943 bytes (24.79 MiB), combined with pilot 31,147,624 bytes. Quantization error at original aligned posts is at most 5.0001 mm. Full-world absolute 2m-to-10m residual median 0.43m, p95 1.58m, p99 3.00m, max37.05m (southwest p95 2.10m, p99 4.39m). Runtime microtile feather remains deliberately separate. See complete manifest.json for per-tile hashes and regional quantiles.
