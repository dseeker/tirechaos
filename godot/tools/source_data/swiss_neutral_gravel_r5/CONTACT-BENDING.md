# Native source contact presentation review

**Optional** `--swiss-last-light-contact-fx` and `--swiss-last-light-contact-bend` require the existing native Last Light road art, original live blades, and verified source mask. Default and Web behavior remain unchanged. The road image is an interpreted source role mask derived from official swisstopo survey data; the underlying terrain traction class is unmodified. Grey/brown dust colors and temporary blade displacement are authored visual approximations, not measured soil or vegetation mechanics.

- Every new soft dust billboard is driven by positive Jolt impulse at an actual existing ground collider. No speed-only airborne emission or solid rolling clumps.
- Existing genuine photographed ambientCG Foliage008 blades acquire bounded vertex-shader bend/recovery only when a positive contact is classified as a mapped verge and the tire is moving. Root positions, alpha silhouette, source normal/scattering maps, and collision semantics are unchanged. Maximum eight temporary marks, about 0.55 s recovery. The GPU footprint is checked against actual source turf roots only in QA; gameplay does not scan all plant instances.
- No physical tire/terrain/body writes or scoring changes.

## Measured route

Original road source artifact: GitHub Actions run 51989314553, artifact 17928041595, SHA256 4fdecb5533c21eeb8ddbf97b69d5c013734db8efd840163164e34460769025e7. Decoded 1600×1600 RGB role mask SHA256 ee23af0eec67667873cca1ce626f40028bd9364cf7031f1c92dc6eb91d3385cf; 0.5 m 321×321 DTM SHA256 2b2c17abe35eba809662383042a3d800ca01f8545d80cab5070e626edb8de34c.

Legal proposed verge release (3623, 900.5), 310° heading, 5 m/s SUV. Source-only 5 m straight projection is actually mapped RGB median/mean [0,254,0] (rounded mean), downhill by 0.32 m, maximum sampled DTM slope 10.9°, minimum interpreted source tree-seat distance 5.76 m. These are selection measurements, not a gameplay claim. The actual hosted headless test uses ordinary public placement and release, preserving original physics, then compares both normal paths and measures source roots under actual contact stamps. Actual native screenshots and visual acceptance remain separate.

Existing exact R5 attempt 52022919935 is unpromoted: all 24 actual trajectories/cameras and score identical, neutral texture visible, but strict exact archived draw count at frame23 differed by one draw and 1,480 primitives due asynchronous turf residency. Fresh paired material/dust review 52123481248 uses identical explicit settled cosmetic source fields at each sparse capture and independently preserves physical state; its original failed raw artifact remains archived.
