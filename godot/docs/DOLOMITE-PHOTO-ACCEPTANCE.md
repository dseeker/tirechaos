# Dolomite Descent — photo-led terrain acceptance

**Status: visual release gate still open.** The terrain survey proves the
geographic elevations and gameplay routes, not photorealism. The player's
review identified rounded, wave-like slopes rather than distinctive cliffs.

## Actual references (not generated images)

- [Schlern from Seiser Alm](https://commons.wikimedia.org/wiki/File:Schlern-seiseralm.jpg),
  photograph by SaKrifieD, CC BY-SA 3.0.
  Shows the plateau edge, sheer faces, fissures, Santner and Euringer
  pinnacles, and dark woodland below.
- [Summit view toward Rosengarten](https://commons.wikimedia.org/wiki/File:Schlern_-_Rosengarten_-_September.jpg),
  photograph by Noclador, CC BY-SA 3.0.
  Shows sharp ridge silhouettes, buttresses, eroded rock and alpine pastures.
- [Schlernhaus from Petz](https://commons.wikimedia.org/wiki/File:140627_Schlernhaus.jpg),
  Ansgar Koreng / CC BY-SA 3.0 DE. Summit terrain close detail, rock debris and
  short alpine turf. Reference only, not a game texture.

A juxtaposition of those first two real photographs with actual survey-pilot
frames was delivered to the owner on 25 December 2026. They are different
camera positions; do not infer exact geometry errors from pixel differences.
The current surveyed launch is the Petz summit, approximately 2,564 m.

## Required changes and proof

1. **Real geography at every scale.** Keep measured ground and existing
   authored fallback separate. Audit actual source-post-to-rendered-surface
   errors on steep faces and ridges at each LOD, not just at the launch.
   Preserve sharp slope breaks with locally finer or adaptive triangulation,
   with seam and collider checks. Do not blanket-smooth escarpments.
2. **Actual image data.** Register native-resolution public aerial imagery to
   the source coordinate system; classify exposed rock, grass, vegetation and
   scree. A top-down orthophoto cannot reconstruct hidden vertical faces or
   overhangs. Seek official oblique imagery or usable point clouds, and use
   licensed cliff photographs for reference. Clearly label inferred or
   authored geometric enrichment, never call it surveyed data.
3. **Cliff representation.** Use slope/aspect/curvature-driven fractured cliff
   surfaces, horizontal rock strata, coherent cracks, buttresses and broken
   talus, with actual 3D geometry where silhouette or parallax matters.
   Near material roughness, normal detail and appropriate PBR relief support
   real geometry, not replace it; avoid repeated wave patterns.
4. **Natural contrast and scale.** Match regional geology, real forest belts,
   grassy summit patches, and distinguish daylight foreground from atmospheric
   distant terrain. Preserve dark directional recesses and avoid white glaze
   on nearly every distant slope.
5. **Whole landscape.** Capture summit launch, escarpments from above and
   below, all principal compass directions, distant valleys, and forest
   transitions. Add a camera close to the actual reference position if
   covered by the measured terrain. Capture before/after with identical poses,
   plus normal gameplay views. Compare each to the actual references, not
   procedural concept art.
6. **Real gameplay.** No artificially inflated/drop-forced tire path or score.
   Verify measured near contact, natural eight-bearing runs, real earned
   progression, seam continuity and low/web geometry budgets. Benchmark real
   Forward+ separately from Compatibility; software GPU captures are not
   hardware FPS acceptance.

Do not ship the surveyed Dolomite as the stable visual release solely because
headless geography or scoring tests pass. The measured map and its terrain,
art and photo-led enhancements remain explicit experimental modes until
the reference comparison and ordinary playable visual quality are accepted.
