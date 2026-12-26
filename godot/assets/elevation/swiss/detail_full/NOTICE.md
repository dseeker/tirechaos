# Optional full Swiss measured survey detail

**©swisstopo — Federal Office of Topography swisstopo.**

Same original pinned 144 SwissALTI3D 2023 native 2 m COGs in the existing Swiss source list. Horizontal EPSG:2056 Swiss LV95; vertical EPSG:5728 LN02 orthometric meters. [Official open geodata terms](https://www.swisstopo.admin.ch/en/terms-of-use-free-geodata-and-geoservices) allow redistribution, processing and commercial use with mandatory attribution. No synthetic source heights.

The existing 42 measured residual pilot chunks in ../detail stay unchanged. Optional full desktop archive contains only 214 additional verified 640m chunks (321² 2m source-aligned posts per chunk), with signed little-endian centimeter residuals to the existing measured 10m DTM triangles and zlib DEFLATE. Complete manifest is generated last after verifying each original COG hash, pilot raw/packed hashes, all source post coverage, and 480 shared chunk boundaries. Until the complete manifest and 214 files are present, runtime explicitly stays on the pilot. Web exports exclude this folder.

Reproduce from exact existing 10m source posts:
```sh
/usr/bin/python3 godot/tools/prepare_swiss_full_2m_detail.py --base-posts /tmp/swiss_10m_posts.f32 --cache /tmp/swiss-full-source --out godot/assets/elevation/swiss/detail_full
```

Desktop opt-in: `--swiss-survey-detail --swiss-survey-detail-full` or `--v04-world-preview --swiss-survey-detail-full`; source only does not imply actual terrain resolution. Where active, existing near 3×3 160m microtile ring plus predictive tile, 8m feather, authored-pond preservation, and exact matching render/physical mesh rules remain unchanged. No promise of a full-map resident 2m mesh.
