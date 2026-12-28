# Everest measured-relative native geometry review — 2026-12-28

**Actual isolated Godot 4.8 Forward+ evidence, not gameplay or release.** This is a private development harness, not a new game scene/control. `tests/*`, `tools/*`, and `benchmarks/*` are excluded by the current native/Web export presets; the compact measured review pack is outside `res://`. The normal game's source, materials, lighting, map, terrain collision, career and defaults are unchanged. See `EVEREST-OPEN-RELIEF-EVIDENCE.md` for source license, data hashes, area coverage, datum uncertainty, and offline full-stage metrics.

## Exact data and safety

Generate a four-tile review pack from the exact audited NPZ (the source is Étienne Berthier, Pléiades 2017-03-23, DOI [10.5281/zenodo.6979691](https://doi.org/10.5281/zenodo.6979691), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), modified measured relative relief only). Pack manifest SHA-256 `4ff10943951372044e6a702f017ceca40374bbce9975e2e1dd18ac4442717a62`. Each tile has 111,747 bytes: 193×193 signed-centimetre values followed by per-post qualification bytes, with ≤0.005 m residual quantization error. The original 30 m vertices, any face touching unqualified source, all tile outer edges and the uncovered control are exactly old geometry. Tile edges taper inward 30 m to avoid mismatching adjoining old source triangles; this transition is a display safeguard, not new measured terrain. No raw imagery, source DEM bulk file, absolute-height correction, or fabricated source fill is packaged; vertical datum remains unresolved.

The actual Godot review invokes original `EverestTerrain.build()` and its original `everest_geospatial.gdshader`, photographic PBR texture bindings, geology color interpolation and existing stage panoramic sky/physical daylight (`EverestVisualCalibration.apply`). A test-only subclass overrides the scenic mesh for exactly four named tiles and the physical activation path; all other 60 tiles remain original scene meshes, and the 64 actual scenic tiles have zero physical bodies. Both arms use identical 5 m geometry density, original terrain coordinate frame, same calibrated lights/exposure and matched fixed 35 mm observation camera (0.12–12,000 m, stage director ranges, but not dynamic gameplay director). Coverage roles remain the original material; no source-derived snow/rock class claimed. The optional surveyed lighting flag was not used. No gameplay actor or profile is loaded.

## Verified local native evidence

A bounded isolated project staged exact original material/terrain/calibration and PBR assets from `6ec0c924093cedbd232500f708386eab801c0448` by checking individual Git blob hashes. This is not a full playable checkout. The real Godot 4.8 binary and official temporary Debian Mesa software Vulkan `25.0.7-2+deb13u1` package (SHA `caf2f7d296b7522efe74e40a74bce762a3ce84c33b53b5e54e1248ac2e0a13a5`) ran on an authenticated local X11 display, actual Forward+ llvmpipe LLVM19.1.7. No hosted Actions or game release.

- Final exact script headless geometry arms clean exit 0; private flag missing and one-byte measured tile tamper each exit 2 with explicit rejection, no successful report. Original shader path verified, both arms 64 scenic tiles and no collision bodies.
- Four final native runs (old/relative × close/medium) clean exit 0, no script/error logs. **16 actual 960×540 frames**, eight matched camera pairs with actual framebuffer reports, same camera pose/lens/exposure in each pair. The two uncovered controls are exact pixel-identical and mesh-identical, PNG SHA `ba2b62a2e9d317218f9bf3ba31331c17605eb84c761396298f8318107da9036a`. Covered source meshes differ as expected; no extra faces in either experimental arm (37,249 vertices and 73,728 triangles per selected 960 m tile). Both use 5 m tessellation: this is **not** a performance comparison to the shipped 30 m mesh, nor a hardware GPU benchmark.

| Tile | Modified relative vertices | Close actual RGB MAE (8-bit) | Medium actual RGB MAE (8-bit) |
|---|---:|---:|---:|
| Summit (4,1) | 32,979 | 5.183 | 0.601 |
| Southwest summit (3,2) | 25,756 | 4.806 | 2.854 |
| Western ridge (0,3) | 35,295 | 4.066 | 0.969 |
| Uncovered (7,7) | 0 | 0 | 0 |

**Critical visual review, not acceptance:** actual summit and western ridge show visibly stronger cliffs, narrow folds and crevasse shapes. At medium distance the large-scale mountain silhouette stays nearly identical (intentional existing 30 m macro shape); coarse fallback and periodic original shader textures remain visible, especially at the southwest void edge. Some dark folds and source residual extremes require independent stereo outlier and normal checks. Old and new current materials look gray/flat, and open edge/horizon in western/uncovered views remains an original stage/world-extension gap. Do not equate this local non-playable render with AAA photorealism, finished Everest stage or corrected absolute survey geometry. Source coverage remains about 47.47% of old posts and 44.77% total activated relative area in the offline experiment, with full-strength 40.00%. Missing regions remain old data.

## Reproduction (existing Godot checkout, native)

```sh
# Generate verified offline NPZ first using the preceding source-audit instructions.
cd godot
/usr/bin/python3 tools/pack_everest_relative_review.py /tmp/everest-relief/everest-relative-candidate.npz /tmp/everest-review-pack
# The actual project is imported normally; the source data pack stays outside res://.
for view in close medium; do
  for arm in old relative; do
    godot --rendering-method forward_plus --rendering-driver vulkan --audio-driver Dummy \
      --resolution 960x540 --fixed-fps 30 --script res://tests/everest_relative_visual_review.gd -- \
      --everest-open-relative-relief-review --relative-review-view="$view" --relative-review-arm="$arm" \
      --relative-review-pack=/tmp/everest-review-pack --relative-review-out="/tmp/everest-$view-$arm" \
      >"/tmp/everest-$view-$arm.log" 2>&1 || exit 1
  done
  /usr/bin/python3 tools/compare_everest_relative_review.py \
    "/tmp/everest-$view-old" "/tmp/everest-$view-relative" \
    "/tmp/everest-$view-old.log" "/tmp/everest-$view-relative.log" "/tmp/everest-$view-comparison.json"
done
```

The exact small native raw reports and paired comparison files are recorded in `benchmarks/descent/everest-open-relative-relief/native-review/`. Source review pack, original source, image frames and bulk arrays are not committed; reproduce from published source bytes.

## Gates before any playable geometry

- Absolute source vertical reference, robust stable-rock co-registration, source-date confidence and extreme stereo-residual review remain unmet. Recover legitimate high-resolution northeast/southeast coverage, not procedural lookalike or restricted orthophotos. Color-calibrated open imagery may improve macro rock/snow only, not reconstruct missing cliffs.
- Replace repetitive flat-looking material layering/texture macro tiling and distant-map voids separately, with actual matched views and physical GPU budget. Design source-corrected mesh streaming/near-far normals and material ownership without periodic tile borders.
- If a native interactive visual-only gate is ever considered, keep it strictly outside the actual tire/companion/snow-front predicted collision ring; restore old geometry before physical activation. Prefer a separate genuine high-resolution physical proposal after alignment rather than mismatched collision/render. No current gameplay/default/public control change. Future actual ray/height/material/snow, route, collision, score, seam, residency, GPU and shipping evidence is required.
