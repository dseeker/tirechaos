# Swiss Alps: authoritative whole-region 2 m native preview

This experimental native package bundles coverage for all 256 playable 640 m
Swiss source chunks (10.24 × 10.24 km extent, 5,121 × 5,121 aligned 2 m posts).
The 42 prior pilot files remain byte-for-byte identical; 214 new files add
25,993,943 bytes of compressed centimetre residuals. The archive is verified at
build time and must be explicitly enabled by the player. There is no runtime
network or optional asset download.

## Play the optional preview

Run the native game with user arguments after `--`:

```sh
./TireChaos.x86_64 -- --swiss-survey-detail-full
```

In the packaged world-tour profile, ordinary survey-detail mode is already
active. The explicit `--swiss-survey-detail-full` flag extends available survey
coverage. For an editor/baseline run supply both `--swiss-survey-detail` and
`--swiss-survey-detail-full`. Omitting the full flag or adding
`--no-swiss-survey-detail-full` retains the 42-chunk pilot and its prior physics.
Missing, incomplete, untrusted or corrupt source files fall back to the original
pilot rather than silently pretending to offer full coverage. Web retains its
existing pilot only: the native archive is excluded from both the Web export
preset and clean/reused browser staging.

Coverage is **available across the whole map**, not baked into a single
multi-million-triangle collision mesh. Physics streams the same bounded 3×3
160 m microtiles around the tire, plus one predictive tile, with 8 m edge
feathering into the established surface. Distant landscape rendering still uses
its existing LOD; complete 2 m source availability is not a claim that every
pixel or every distant triangle is rendered at 2 m. The data cannot reconstruct
vertical overhangs that heightfields cannot represent. Native GPU art quality and
newly activated whole-map trajectories need their own acceptance review.

## Deterministic native build input

- Source: ©swisstopo swissALTI3D 2023 native 2 m COGs, EPSG:2056 geometry and
  LN02 numerical elevations (EPSG:5728 indicated by official asset identifier).
  All 144 tiles (162,769,384 bytes) are validated against official pinned STAC
  SHA-256 multihashes. Attribution and terms in
  `assets/elevation/swiss/detail_full/NOTICE.md`.
- Base post SHA-256: `25db3d3b378398beb2842ce84d2d422135db7d5030c640b4943791522449e96b`.
- Canonical manifest SHA-256:
  `2b6fef5f1e800f2f99a6f614b16b9b5abb383387e2cd3c74b930f82c965e36e3`.
- Canonical ZIP SHA-256 (26,237,764 bytes, fixed metadata and ZIP_STORED):
  `0a1f98ebecd64607df762fb0d5e6d3ea6640f229a47f53ff86df13d4e33c702f`.
- 480 exact shared source boundaries; no NoData holes; max quantization error
  0.00501 m. The independent Python verifier checks old and new packed/raw
  hashes and seam equality before staging. The runtime opt-in checks the pinned
  manifest and every packed file SHA before activation.

`tools/stage_swiss_native_archive.py` validates a checksum-keyed cached archive,
regenerates it from the official source at build time if not cached, or
canonicalizes the prior independently verified review ZIP offline. All operations
are within an isolated native staging project. No generated full data blobs are
committed to Git; the preview PCK is self-contained.

`tools/build_swiss_full_2m_native.sh` creates a Linux native preview from the
committed tree, imports actual desktop assets, stages the exact archive, checks
worker and Jolt collision geometry, exports the native executable and then
runs that executable twice outside the source tree. The baseline invocation
must not activate the full archive; the opt-in invocation must show all 256
source chunks accessible and actual Jolt ray contact on newly covered geometry.
Raw logs and package checksum manifests are preserved. Windows and Apple
Silicon export presets explicitly include the same native archive when staged;
this isolated workflow cross-platform package acceptance is not implied by the
Linux witness. The dedicated Actions workflow has artifact-only read permissions,
no Pages or release publication, and no effect on core regression/deployment.
