# Reversible prior four individual tire source cases (source only)

The reviewed all15 source-equivalence composition is separate from this rollback candidate. This branch restores the exact released 6ec original default tread atlas and all 45 original native card paths and provenance. The reviewed 67ed atlas differs from 6ec **only** in motorcycle row 3; its exact full file is retained at `source_art/artec_motorcycle/observed_career_tread.png`. Twelve actual previously rendered review card PNGs (stock/custom/elite for motorcycle, mini car, performance car, heavy truck) are preserved byte-for-byte in the separate `garage/individual_source/` folder. No new image is synthesized, and card provenance is preserved.

Independent default-off switches; explicit negative always wins:
- `--tire-motorcycle-source-v1` / `--no-tire-motorcycle-source-v1`: reviewed measured relative motorcycle tread row and its three optional genuine cards.
- `--tire-mini-car-source-v1` / `--no-tire-mini-car-source-v1`: reviewed mini car source photo luminance and three optional cards.
- `--tire-performance-car-source-v1` / `--no-tire-performance-car-source-v1`: reviewed performance car (internal id luxury_car) source photo luminance and three optional cards.
- `--tire-heavy-truck-source-v1` / `--no-tire-heavy-truck-source-v1`: reviewed heavy truck source photo luminance and three optional cards.

Existing historical `--tire-road-photo-baseline` and `--tire-truck-photo-baseline` still override their matching optional sources/cards. All five existing pair/giant flags remain independently reversible, disjoint IDs; no public default switch is changed.

Original physical specs, fittings, collision envelope, career, style, score and save remain unchanged. No promise of calibrated individual PBR or exact manufacturer reconstruction. The original source/capture/provider notices and hashes remain in their exact existing files, including optional copies of the reviewed native stock/livery provenance. Source and local exact comparisons are not native/actual Web visual acceptance. Before public integration, prove actual player switches, stock/legacy and per-class options in real native and browser, including livery and fitting preservation.

## Exact local source check

`tests/legacy_prior4_probe.gd` reads actual generated mesh and all three livery materials, imported selected tread source row, existing PBR channels, optional photo bindings and all 45 actual card paths, SHA256 and decoded dimensions. Run the new source in 18 named flag arms: baseline, prior4-all, only-motorcycle, only-mini-car, only-performance-car, only-heavy-truck, no-motorcycle, no-mini-car, no-performance-car, no-heavy-truck, legacy-material-negatives, all-nine, all-negative, all-no-bike, all-no-industrial, all-no-loader-suv, all-no-farm, all-no-giant. Each no-* arm activates all corresponding positives first and the named explicit negative; legacy-material-negatives enables four prior flags plus existing road/truck baseline flags. Make separate actual source references on exact released 6ec (probe with `--legacy-released-reference`) and reviewed all-class aa508 with five previous flags on, saving released-probe.log and reviewed-all-probe.log. Save every candidate probe log with the -probe.log suffix; validate using `python godot/tools/validate_legacy_prior4.py <log-directory>`. The original exact released native thumbnail QA remains unchanged and is expected on baseline and all-negative. Source checks are different from actual game and exported Web QA.

