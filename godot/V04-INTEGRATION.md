# v0.4 open-world development integration

This branch is a development build, not a release. The v0.3 release candidate remains frozen while its full native, browser and packaging checks finish. The larger terrain features retain preview switches until integrated gameplay and platform tests pass.

| Workstream | Integrated source | Current evidence |
|---|---|---|
| Career tire scale | Measured physical tires, fixed-world framing and cow mass | Independent native scale and kinetic-contact tests; recheck after combined stage layouts. |
| Irish Meadows | 1.44 × 0.96 km authored field, physical rocks and terrain-aligned targets | Integrated 1 m/2 m collision tested; fresh combined starter progression running. |
| Highland | 2.88 × 2.24 km authored terrain, valley markers, disconnected walls, distributed cartons | Integrated 1 m grid real Jolt checks; actual progression must be revalidated. |
| Dolomite | 5.12 km square radial terrain, eight bearings, shared predictive streamer | 171/171 shared density collision assertions across Irish, Highland, Dolomite and independent natural runs; radial career clearance remains to be verified on combined build. |
| Caldera | 4.48 km square radial crater, lava fissures, existing physical score targets | Combined geometry 34/34 and compass release 15/15; career clearance pending. |
| Swiss Alps | Surveyed 10.24 km square DTM, measured 2 m near-detail option, 360° peak, ponds and Terrain3D optional visual bridge | Combined radial geometry 12/12; actual scene handoff and progression pending. Terrain3D visual seam and physical interpolation are under active development; authoritative custom physics remains. |
| Everest | Existing surveyed original 360° true-scale scene | No terrain changed in this integration; actual earlier eight bearing terminal audit separate. |

Combined headless editor import succeeded. Initial combined actual geometry assertions: **217/217**. This is not a full release pass, GPU benchmark or claim that all natural career gates pass. Tests and evidence are retained as reproducible development checks. Agent-specific options are intentionally kept separate until their respective integration milestones.

## Preview switches

Use `--irish-scale`, `--highland-scale`, `--dolomite-radial`, `--caldera-radial`, `--true-scale-swiss` (capture-mode explicit handoff), `--regional-dense-terrain`, `--caldera-dense`, or `--swiss-survey-detail` as appropriate. Actual next-generation Swiss stage handoff is already wired. Test default and preview options independently; do not make test-only profile grants or geometry flags production defaults. Enable new profiles for normal next-generation play only after the combined career gate and platform checks.

## Stage-wide regional render and physical evidence (development checkpoint)

On the integrated source at 5ac80c4, independent Godot 4.8 headless checks passed:

| Profile | Result |
|---|---|
| Dolomite full-map landform and PBR | 53/53; 288 positions, eight bearings, four altitude bands, real rolling tire |
| Industrial outdoor material and responsive layout | 12/12; five distinct regions, bounded geometry and existing physics |
| Industrial long course | 17/17; actual natural rest and separate physical out-of-bounds, not an arbitrary finish |
| Caldera distributed geology | 11/11; 144 macro outcrops across eight sectors/nine bands, 264 reference positions, eight real Jolt rays; zero unprotected near sites |
| Caldera controlled outcrop impact | Actual 7 m/s contact, 2.429 Ns evidence, rebound and score 157; controlled diagnostic, not a natural career pass |
| Swiss geographic material coverage | 6/6; actual native physical and normalized material configuration; 16,641 geographic survey samples |

Raw logs and compressed actual traces: [combined-v04-regional-final](benchmarks/descent/combined-v04-regional-final/).
These tests validate geometry/material inputs, runtime scene integration and actual collision where indicated. They are not visual approval: inspection of rendered Caldera and Swiss frames still exposes distant seams, asset repetition and simplified props. Native matched photographs, wider map sampling, natural career progression and exported browser behavior remain independent gates. No claim of hardware GPU performance is made from the software-rendered captures.
