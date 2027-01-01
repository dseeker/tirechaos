# Coherent Dingle C source-ground mineral detail (held review)

Direct source baseline 7f6267a506375cb0913381378b28907b734aacef. The
existing C near-ground material is exactly retained with the new flag OFF.
Native Forward+ only; requires actual C geography, actual habitat and C source
ground. Explicit negative always wins. No Web asset addition or runtime default.

## Why
In actual clear-fog native run 53200522648 (older exact e304 source, not a
claim about newer photo-grass pixels), a CPU reconstruction of source triangle
rays projected 2955 tan pixels at the far crest; 2927 mapped class11 hedge
source, i.e. 99.05%. At least 694 were exact same class/OID interiors, not simply
boundary alias. This projection is diagnostic, not native G-buffer/visibility.
The existing 1m compact path PBR is applied to almost every DIRT class, which
visually turns woodland/hedge substrate into roads. Existing near normal
depth .75 already applies; do not fix by globally sharpening or recoloring grass.

The candidate uses dark source mineral substrate for mapped woody ground,
not a hedge or leaf-litter scan; dry heath gets rock-dominant substrate.
Actual Ways, exposed rock and mapped class16 channels retain source families.
For dry mapped16, the wet-mud source's 10th percentile roughness is .239;
.24 replaces the existing .60 floor only in exact in-bounds source DIRT, no
authored water recipe triangle. Same 16m interior fade and unchanged stock
on all physical edges/exterior. Existing licensed source maps:
- Grass Path 3 (Poly Haven CC0), 1m stock metric
- Rock Ground (Poly Haven CC0), 2m stock metric
- Brown Mud Rocks 01 (Poly Haven CC0), 1.3m stock metric
- Other existing grass maps unchanged. No new texture or sampler.

Three-corner phase blend uses the stock UV metric, derivative rotation,
inverse normal rotation, same source phase for albedo/normal/ORM, and
normalized smooth corner weights; fades90–140m on eligible dominant source,
up to nine extra reads only there. Original grass, real source recipe
water, and exterior geometry/physical/lighting/score untouched. No new paint
of actual waterways, no fake hedges.

## Source verification (not native raster)
`python tools/verify_irish_dingle_c_dirt_source.py .` uses exact native
346801 class posts, 266483 class-grass posts protected, 2400 exact outer posts
protected, 53788 eligible source-class posts before actual recipe exclusion.
Actual texture stock/phase periodic correlation 1→.740 path, .620 rock,
.627 mud, mean linear luma shifts .00039/.00087/.00108 and sampled phase
continuity max 9.73e-6. This is a CPU source probe; GPU interpolation and
actual recipe mask remain independent native gates. Focused actual Godot4.8
registry 9/9, exact binder and exterior binder headless check-only passed.
Full pure registry requires full gameplay ImpactSpectacle dependencies and
was not run in the tiny fixture. Dummy/headless import is not native shader
compilation; native Forward+ actual shader and matched images still required.

## Matched native follow-up
Stock/new/explicit-negative same true C source and unchanged physical profile,
lighting and exact cameras, same verified fog/exterior art if selected.
Photo grass off for isolation. Stable actual terrain owner, actual atlas
source bytes, source/renderer/material receipt and physical class+mesh/score
must match. Native source GPU compile required. Exact stock/negative PNG
identity; confirm GRASS/water/source edge control shots, real source class11
(978,-226), Ways21 (34,-452), channel16 (708,-22), heath9 (36,-344), rock10
(720,10, only 2m radius, use carefully). Verify actual class and site at camera
target before capture, not assumed from CPU anchors. Preserve original
near/mid/crest poses as separate editorial comparison. Old geometry and palette
RED remain historical, no claim of photoreal or deployed quality.
