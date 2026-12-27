# Montanaia actual photographic cardboard surface review

Native candidate explicitly enabled by `--montanaia-cardboard-pbr-review`. The real source is ambientCG [Cardboard002](https://ambientcg.com/a/Cardboard002), described in the official API as height-field photogrammetry. [CC0 license](https://docs.ambientcg.com/license/). Original archive `Cardboard002_1K-JPG.zip`, SHA256 `c9e666f77d36889873c5e9cfcdd470f153802ac3025cb0d3f765b64725184f2c`. Official source download `https://ambientcg.com/get?file=Cardboard002_1K-JPG.zip`.

512x512 runtime derivative maps: Pillow LANCZOS from original 1024x1024 source, JPEG quality 96, subsampling 0, optimized; no synthesized details, gamma regrade, or AI texture. Original and derivative SHA256:

| Map | Original | Runtime |
|---|---|---|
| Color | 94443ec58d123a5bb99a54ae21beb53ce6a70247f52035688678625a31cbddde | a19d0f4a46d2c0de3ebd7a2838087ab50d73ec9b5238d0501c817c969a7737f5 |
| OpenGL normal | 29e8ff279deac531a5ca793fdde60fe1da36367eaca82fcab6832448d6a14f5a | 4c02dffa262926d2d4aae2401f5d840d36088591eb4149639e473c18a50b41f9 |
| Roughness | 39ead79d0e19ec7470a6bf95dc69e268ddc4079160763db423d93ca9a1fae90e | 2de2216a6fcbca9760ce5e06345e2e79bb0c863294cf372671fac553d0c88cf5 |

Local triplanar texture follows each actual detached panel; no world-locked crawling. Candidate uses the exact six existing panel visual meshes, exact masses, hull dimensions, inertia, contact and existing board reference. Normal scale .25 and 1/m local mapping (one original sample tile cannot repeat across the .68m longest panel), source roughness map, non-metallic. Initial .8 strength /2 per meter candidate native A/B52142179514 had physically exact parity but conspicuous directional normal banding on actual close-up; visual review rejected initial candidate. This retake uses same exact source maps, lower physical bump presentation, no geometry change. No collision/normal force/terrain/scoring/fragment-motion changes. Default and Web without explicit review flag unchanged. Exact native 19°/8m/s real tire launch captures original carton B2-SITE-00 at actual solver contact and later impact frames. Original real source ground and corrected irregular flecks/dust presentation retained in both arms. Assess actual screenshots before approval; no marketing claims.
