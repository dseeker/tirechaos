# Everest native uncertainty and material review — 2026-12-28

**Actual isolated non-playable Godot evidence.** No original source, game shader, collision, navigation, public control, career, release or terrain defaults changed. Original 2017 Berthier 4 m source remains intact; absolute vertical datum/registration and genuine dated source color remain unverified. Read `EVEREST-SOURCE-QUALITY-MATERIAL-AUDIT.md` and `EVEREST-NATIVE-RELIEF-REVIEW.md` for exact original source hashes, diagnostic uncertainty and measured relative geometry.

## Exact bounded candidate and old fallback

`tools/pack_everest_uncertainty_review.py` independently regenerates the same 66 diagnostic local-extremum centers from the pinned native 4 m source, reads the exact previous compact relative pack and quality audit, then creates four 260,743-byte review tiles. Manifest SHA `30f1adc11c99be922cd7f840fecd3d07b1ee06a24e7178aa3552b6843d66c766`. Pack bytes reproduced identically. Original measured signed centimetre residual is retained separately; new review qualification excludes a 12 m radius around each flagged native source center, with 7.5 m inward diagonal-safe margin plus 30 m transition inside still-valid source to zero old fallback. No source height replaced, smoothed or interpolated across voids. Material mask has the same conservative quality qualification, explicit confidence taper and zero outer edges. Every face touching unqualified source has zero relative replacement and zero material change; all old 30 m posts and outer tile edges remain exact old in both geometry arms. A flag is not certified stereo error.

| Tile | Old measured qualified posts | Uncertainty-qualified posts | Measured vertices changed by uncertainty | Largest relative displacement removed |
|---|---:|---:|---:|---:|
| Summit | 35,579 | 35,569 | 97 | 1.45 m |
| Southwest summit | 29,139 | 29,048 | 1,236 | 13.40 m |
| Western ridge | 37,237 | 37,203 | 524 | 20.81 m |
| Uncovered | 0 | 0 | 0 | 0 |

Only 135 originally qualified review posts were excluded; these are the three matched view tiles plus uncovered control, not a whole-stage adoption or coverage claim. The previous full-stage offline 44.77% activation remains only a prior candidate. `tests/everest_uncertainty_material_review.gd` is a private native-only non-playable harness, never connected to game menus and excluded by existing export presets. It keeps original `EverestTerrain` / stage calibration / actual PBR assets, zero physical bodies, only 64 scenic tiles. Material candidate `tests/everest_relative_material_review.gdshader` is test-only; the existing gameplay shader is unchanged. Two actual PBR scale/rotation projections use aligned diffuse/normal/roughness samples; rock luminance neutralization eases from .83 to .55 and normal distance fade from original 110–980 m toward 180–1,400 m only where explicitly source-confidence-qualified. Lighting/exposure, old source geology channels and geometry are held constant in material comparison. This is artistic reuse of existing licensed PBR scans, **not observed or dated Sentinel chroma**.

## Actual paired results

On the exact prior isolated project using actual Godot4.8 X11 software Vulkan Forward+ renderer, six native arms measured/quality/material × close/medium clean exit 0 with no errors; 24 actual 960×540 frames. Strict comparator confirms every measured frame is pixel-identical to the previous native measured-relative render, same actual camera pose and light, quality→material geometry hash/attributes identical on every tile, three covered tiles only are assigned new review shader, uncovered source remains mesh-and-pixel-identical in all arms. Headless three arms clean; missing explicit private flag and one-byte tampered pack/mask each exit 2. Current geometry density exactly matched across all arms; software Vulkan is not a GPU benchmark.

| Actual view | Quality RGB MAE vs measured (8-bit) | Artistic RGB MAE vs same quality geometry (8-bit) |
|---|---:|---:|
| Summit close | .0030 | .802 |
| Southwest close | 0 | 1.688 |
| Western close | .0465 | .461 |
| Summit medium | .00003 | .069 |
| Southwest medium | .1589 | .913 |
| Western medium | .0038 | .056 |
| Uncovered, both | 0 | 0 |

Source uncertainty experiment passes technical hard-fallback and unchanged-prior-view tests. Geometry changes are very localized, existing folds remain, and the unchanged original material remains obvious. Individual flagged folds still require independent source confidence; small pixel deltas do not prove a diagnostic flag is a bad stereo point. **Material candidate rejected for visual promotion**: some southwest rock becomes warmer and mixed scale texture differs, but improvement is modest; original repeated-looking gray texture, flattened macro contrasts and distant map-edge void are still prominent across actual views. The material candidate does not qualify as photoreal, source-observed local color, or a proposed user default. It introduces more samples in covered regions; hardware performance still untested.

Next: separate legitimate source-qualified dated chroma trial (see `EVEREST-SENTINEL-MATERIAL-PLAN.md`), source quality/vertical registration and geology-scale texture/normal redesign, full-stage horizon geometry, matched in-engine review on real GPU, and only then physical integration/route/snow validation. No arbitrary saturation, unqualified synthetic fill, or absolute map claim. No hosted Actions run for this review.

```sh
# In exact existing Godot checkout, after the previous measured-relative pack and source-quality audit:
cd godot
/usr/bin/python3 tools/pack_everest_uncertainty_review.py \
 /path/to/Khumbu_2017-03-23_DEM_4m.tif assets/elevation/everest/everest_manifest.json \
 /tmp/everest-review-pack benchmarks/descent/everest-open-relative-relief/source-quality.json /tmp/uncertainty-pack
for view in close medium; do
 for arm in measured quality material; do
  godot --rendering-method forward_plus --rendering-driver vulkan --audio-driver Dummy --resolution 960x540 --fixed-fps 30 \
   --script res://tests/everest_uncertainty_material_review.gd -- --everest-open-uncertainty-material-review \
   --relative-review-view="$view" --relative-review-arm="$arm" --relative-review-pack=/tmp/uncertainty-pack \
   --relative-review-out="/tmp/everest-native-review/uncertainty-$view-$arm" \
   >"/tmp/everest-native-review/uncertainty-$view-$arm.log" 2>&1 || exit 1
 done
 # Prior final-$view-relative/PNG frames must be in same output root to prove exact repeat.
 /usr/bin/python3 tools/compare_everest_uncertainty_material_review.py /tmp/everest-native-review "$view" \
  "/tmp/everest-native-review/uncertainty-$view-comparison.json"
done
```

Exact actual raw reports, comparison results, pack manifest and logs are under `benchmarks/descent/everest-open-relative-relief/uncertainty-material-review/`. Bulk source, pack and PNGs are not committed; regenerate from exact published source.
