# Held optional Irish measured outer visual sampler

Exact source base main15a0b5ebff14b8da39f59de5697b0ecbb8f35e71. Source-only optional runtime; direct actual headless source resource and guard QA passed, no full stage/render. Default OFF and browser unchanged. See separate docs/irish-measured-horizon-plan branch for real source provenance.

## Exact source pack

Actual public 2021 GLO30 same source-family DSM, verified bounded COG range acquisition total4,878,810 bytes. 232² actual 30m ITM posts, 6960m extent, 10,000 old source posts preserved bitwise, 43,008 original measured far posts, 816 source-overlap taper posts (max residual correction0.1762m), no invented far height. Source geometry is a DSM, not ground-only fine LiDAR. Source bounds are post-center rectangle6930m, not the extra 15m around pixel edges. Existing physical old map remains exact; source visual sampler only routes surveyed apron height/normal bounds/spacing, including existing old microrelief exact at core center range and tapered outside.

Actual separately dated Sep18 2024 Sentinel-2 L2A 10m optical source, 692² raw DN acquired using only12 approved COG blocks, cumulative16,254,712 bytes including original/rechecked headers. Actual SCL source core100% valid. Legacy EarthSearch flag earthsearch:boa_offset_applied=true contradicts raster offset -.1. First interpretation applying advertised -.1 rejected (0.276% positive valid); provider [known metadata issue](https://github.com/Element84/earth-search/issues/9) and [legacy COG offset clipping method](https://github.com/Element84/earth-search/discussions/26) support no additional offset; excludes DN<=1 clipping. Provider-qualified corrected 99.9033% actual valid full,100% core; independent absolute radiometry unverified. Only normalized source chromaticity for outer macro color; no source luma override, no fine texture/ortho/height claim. Invalid neutral. Existing PBR core/landcover not changed; existing native shader untouched.

External immutable development-only files:
- irish-outer-height-232.f32 215,296B SHA256 4c582f51cd63a3b408980c62ce62de64b21d08ce8ee175bf99f695b0454910b9
- irish-outer-chroma-680.rgba8 1,849,600B SHA256 6a74d75cf0bfb6320cefa89b4ccea01e75f73305960cb73b66a6f069eaeac718
- External color field 680×680, 371,728 actual valid outer texels, all90,000 original core mask pixels alpha0, invalid RGB neutral/alpha0. Color source extents are smaller than source relief; no color beyond actual valid optical source. Texture is ratio-linear encoded0..2; no source-color conversion. Hard interpolated-valid guard and exact old rectangle exclusion, only distant_backdrop, max35% chroma blend preserving original material luma. Independent flag; color invalid leaves legit geometry optional, not vice versa. No source download at runtime, no public data bundled in repo.

## Gates (direct source headless run; full stage/render still held)

```
godot --headless --path godot --script res://tests/irish_measured_outer_source_qa.gd
godot --headless --path godot --script res://tests/irish_measured_outer_source_qa.gd -- --irish-measured-horizon --irish-outer-source-pack=/absolute/folder
godot --headless --path godot --script res://tests/irish_measured_outer_source_qa.gd -- --irish-measured-horizon --irish-measured-horizon-color --irish-outer-source-pack=/absolute/folder
```
The actual game named profile also requires --irish-mapped-foothills native. Match actual old/far source/outer color as separate render arms at fixed poses and identical lighting. Test missing/malformed source pack exact OFF, color missing geometry-only, compatibility/Web original shader, all original physical query/route/source/landcover unchanged, actual normal legal launch and physical parity. Native GPU/perf and visual source acceptance separately. Do not claim completed until actual imports/tests and native inspection.

Required attribution for modified data: produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved. Contains modified Copernicus Sentinel data [2024]. Existing National Land Cover source © Tailte Éireann and Environmental Protection Agency, CC BY4.0, unchanged. Official [DEM terms](https://dataspace.copernicus.eu/explore-data/data-collections/copernicus-contributing-missions/collections-description/COP-DEM); [Sentinel terms](https://sentinels.copernicus.eu/web/sentinel/terms-conditions).

## Actual source gate, 28 Dec 2026

Godot 4.8 headless actual project cached runtime4288502 (current main15a0 delta only VERSION and five QA files; runtime source exact), all five candidate blobs verified, cached assets read-only. Source direct profile/material resource and guard check actual exits0 for OFF, geometry-only, geometry+color, missing pack, corrupt color with valid geometry. All 10,000 old source posts, old core query and exact physical bounds equal in every arm. OFF/missing original scenic bounds6080m/40m and original native shader; ON measured6930m/30m, sample old horizon43.6423195856517m → actual measured79.5088375451742m. Color shader only when separately requested and exact external source; malformed color retains measured geometry + original shader. No full stage, GPU shader compilation, direct Web export, collision simulation or visual acceptance claimed. Native game matched render and natural launch still separate gates.
