# Irish Sligo native source lattice (held review)

This adds an independent **source-only** native Free Exploration terrain library. It is not connected to the public Ireland map, stage chooser, launch, save, career, scoring or Web/iPad. Do not describe this as a playable or photorealistic map before real collision, navigation, renderer and comparative art gates.

* Exact data archive parent `6b5bfcbb33a238e0f4d441fa064a5fbfb7c7e55b`, source-pack manifest SHA-256 `b155ead3d175a2033d6327279b8e38acf4b7418c5279e89734d16df9769abf15`. 10,400,481 finite original source posts; 406 measured 161×161 shared-endpoint chunks, 31 hash-pinned shards. Original native spacing 0.9999891098139183m E, 1.0000114147635402m N. No geographic resample, invented grade, or terrain beyond source.
* Native affine: world x=-12+(E-E_launch), z=N_launch−N, y original DTM elevation metres. World launch (-12,209.63999938964844,0) at measured centre E580420.2908712206,N815059.7955792444. The source affine remains double precision in the manifest; Godot vertex x/z coordinates are represented once as float32 and shared exactly by every mesh. Original landcover class IDs are retained and are NOT the old Irish mapped terrain enum. Fine collision and render use the same source-post triangular diagonal. Coarse visual-only interiors sample original posts; every outer edge retains all 161 original post vertices, so adjacent tile LODs have no geometric T-junction.
* Native desktop only, explicit `--irish-sligo-native-free-review`, negative `--no-irish-sligo-native-free-review` wins. The future caller must provide true recordless Free authority; no persistent setting or game load path here. On hash/shape/source fault or leaving measured map, stop explicitly; do not silently substitute synthetic terrain. Fine collision tiles use static Jolt shapes, identity transforms, bounded 3×3 window plus at most 3 ahead tiles; synchronous safe-boundary replacement only. Raw-data cache limit 25 tiles/4 shards. Coarse visual map deliberately remains an unqualified reference, not a performance improvement or high-quality material system. A future gameplay pilot must measure memory, streaming hitches, actual native raster, real launch/return and natural terminal separately.

## Actual independent source gate

Use a fresh disposable XDG data/config/cache home containing `sligo-native-qa`; never a personal save. Exact complete source manifest must be checked before/after; do actual full editor import and strict parser first. Run positive and independently fresh stock/negative processes:

```sh
export SLIGO_NATIVE_QA_ISOLATED=1
# Optional external exact verified pack; default res://assets/elevation/irish_sligo_native
export SLIGO_NATIVE_QA_PACK=/absolute/verified/pack
godot --headless --path godot --editor --import --quit
godot --headless --path godot --script res://tests/irish_sligo_native_grid_qa.gd --check-only
godot --headless --path godot --script res://tests/irish_sligo_native_grid_qa.gd -- --irish-sligo-native-free-review
# Separate fresh disposable homes for each:
godot --headless --path godot --script res://tests/irish_sligo_native_grid_qa.gd --
godot --headless --path godot --script res://tests/irish_sligo_native_grid_qa.gd -- --irish-sligo-native-free-review --no-irish-sligo-native-free-review
```

Actual positive witness requires 322 exact shared source endpoints, actual shared fine mesh coordinates/normals, all original coarse/fine boundary vertices, measured Jolt collision shape/rays across seam (88 actual hits, <=2mm source-vs-Jolt), repositioning the independent collision window and explicit boundary/fault handling. Raw `user://sligo-native-grid-witness.json`; no gameplay, renderer, physical device, performance or photographic claim. Stock/negative must not load a source tile. A runtime parser or gate failure remains RED; no automatic retry or assertion waiver.

## Attribution and limitations

Contains Irish Public Sector Data (Geological Survey) licensed under a Creative Commons Attribution 4.0 International (CC BY 4.0) licence. National Land Cover: © Tailte Éireann and Environmental Protection Agency, CC BY 4.0. Source capture dates circa October 2017 DTM and 2018 National Land Cover. Original source/licence/receipts are in the data archive manifest; no satellite photograph is included or claimed. Landcover categories are independent measured source-post-centre raster classes; no semantic remapping into the existing map.
