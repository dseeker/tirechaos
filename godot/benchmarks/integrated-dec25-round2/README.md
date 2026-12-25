# Second integrated roadmap pass — December 25

Actual final full-suite run starting at `d4148c4`, with the later `61e6ba8` editor-state isolation fix only. **All 35 suites passed, 1,248 assertions, 65 trace validations**. The pre-regional full regression also passed all 34 suites, 1,187 assertions, 65 validators. The first run overlapped harmless isolated art/Trial capture follow-up merges; the final run covers the combined runtime. The QA runner's import-state isolation was corrected separately and the clean editor import re-run with no reported errors.

## Integrated milestones

- Cinematic physical optics 24–35 mm wide, 50–72 mm impact, physical focus tracking/EV, subtle fringe under HUD, replay; native five-frame controlled lens fixture and measured pixel edges, not full-game footage.
- Contact-driven hollow carcass: measured 3.7% resting/31.7% hard impact squash, asymmetry/elasticity, stable rigid solver. Native contact fixture. Physical micro ruts and truly compliant collision geometry remain open.
- Licensed regional art, calibrated weather skies, scanned limestone/rock/fir, glacial ice and distinct shallow Swiss ponds. Still iterative, not production photorealism.
- Five earned consumables, hoop/ramp/ricochet/timing skill scoring, six bonus missions. All ten physical tire types and all six campaign regions still tested.
- All seven physical Tire Trials MVPs, 11-entry mode hub; real 18 golf holes and five distinct new trial mechanics.
- Tire Storm five physical arenas, 100/300/500 capacity, natural barrel pulses and chain scores, local record persistence; native Urban result validated.
- F12 persistent desktop settings, independent audio buses, native 3D resolution/MSAA profiles, lens comfort and camera motion controls.

Evidence files in benchmarks/descent/cinematic-lenses, contact-deformation, campaign-content, regional-art; benchmarks/avalanche/regions, tire-trials-advanced, player-settings. Combined actual traces separately archived. All improvements scoped to Godot, original web project unchanged. Software renderer and fixtures do not establish production hardware FPS or audible playback quality. Track the full remainder in DESIGN-TRACEABILITY.md.

## Final scenic follow-up (b00490f)

Opened render-only distant skyline, distance-scaled PBR and removed phantom background ice/tarn masks. Same collision mesh, water boundaries, physical targets/terrain and route logic. Six affected integrated suites rerun: **218 assertions, 6 trace validators, all pass**. Updated regional suite 69 instead of 61 checks. Taken together: 35 unique suites, **1,256 unique assertions and 65 trace validations**. Native scenery frames show the improved materials but steep near-playfield procedural walls and repeated distant folds are still not photoreal. Authentic geomorphology/erosion, scalable summit, ridge silhouettes and more modern terrain LOD require a dedicated physical-route-revalidated terrain milestone.
