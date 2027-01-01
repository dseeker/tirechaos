# Coherent Dingle C near dry-grass source micro-relief (held)

Separate optional native Forward+ review, not a physical terrain or tire
deformation. Direct corrected DIRT source parent 2dae582b717b25b7850a9bd3719bcb05c7e3b85f.
Original C and independent DIRT shader bytes and selection unchanged when
this flag is OFF. Explicit negative always wins; native only.

## Actual source and causal change

Prior actual native photo-sward A/B 53202236235 showed tiny sparse dark
photo-blade silhouettes instead of old fern-like groups; actual base turf
remained yellow-green flat. This is a separate ground-only experiment, not
a change to grass geometry, leaf lighting, palette, exposure or roughness.

Existing licensed ambientCG Grass005/001 source displacement originals:
- Grass005 1024², SHA256 `5561732fa24d512132bbf84eb6c517fba82eb83d55bdfeac51cda60a7a2c2aac`,
  same stock 1.35m material UV; provider does not specify metric dimensions.
- Grass001 2048², SHA256 `1c6b8ad765f374958cc3fb35e4965830d3f967ec5764957d913c07494d8ea12d`,
  actual provider 1.4m tile, exact existing source UV.
- Source manifest and license from existing `assets/irish_turf_relief/`.
  Provider displacement is generated using photogrammetry; source is not
  verified Irish geographic photographic ground or absolute measured depth.

The new grass-specific shader retains the six original PBR sets, two source
linear displacement samplers (21 total vs 19 stock/DIRT), and same existing
normal rotation, strength, AO, roughness, spectral field and light response.
Along the actual eye ray projected on the actual source visual mesh normal,
the relative recorded height is sampled with the same original metric UV
and explicit original UV derivatives. Six to twelve steps, two bounded
intersection bracket refinements (max15 height reads/map, 30 if both
layers contribute). No additional normal/roughness/color fetches or synthetic
directional self-shadow. Shift existing albedo, normal and ORM together.

Art-directed maximum depth .018/.028m, not a physical measurement; max UV
travel bound .054/.084m. Angle fade .15→.28 cosine and .90→.995, distance
6→14m, exact outer 16m interior fade. Dry physical GRASS classes1/8/12
only, source support requires exact four original posts with same source
class and polygon ID; site0; physical DIRT, mapped wet grass22, any authored
recipe, unsupported source, exterior backdrop and all outer edges protected.
Actual source classification, collision, geometry, source heights, actor
inventory and gameplay unchanged. No Web height-map or shader inclusion.
Optional independent DIRT still selected by original shader when relief OFF.
Relief ON with DIRT OFF has stock DIRT output; both ON selects grass shader
with explicit known DIRT uniform. This preserves existing exterior owner
exact shader ABI acceptance and actual qualified exterior shader unchanged.

## Actual source proof (not native raster)

`python tools/verify_irish_dingle_c_grass_relief_source.py .` (NumPy, Pillow):
345,600 native cells, complete actual class/polygon raw hashes; 302,112
same-class+OID supported cells, of which 236,110 dry class eligible and 12,972
mapped wet class protected. 74 actual authored pond recipe triangle keys,
44 otherwise dry-source eligible, all excluded by actual site-code guard;
zero modeled leaks. All ten analytic fade/guard controls exact zero.
Actual original level-0 CPU texture sample, 24,000 UVs per eight view angles:
max sampled source travel .04993/.07340m, less than strict .054/.084m bounds.
With bounded two refinement samples p95 relative intersection residual at
view cosine .28 reduced from .103/.268 to .017/.124 (CPU level0, actual GPU
mips/temporal shimmer still must be measured). No absolute physical relief
or rendering/performance claim. Actual focused Godot4.8 registry16/16 and
full actual 503/503 in isolated warm project; binder, exterior binder,
regional streamer and native registry parser exit0. Actual native shader
compiler and matched raster await held review.

## Native qualification plan

Same source and actual fitted camera poses, original geometry/lighting/normal
and wide exterior geo/fog ON, photo/gust OFF. Native actual F+ full source
asset hashes and current shader texture bindings, strict old stock+explicit
negative PNG identity. Use independent arms DIRT held OFF for grass-only
causal A/B and optional fourth/fifth DIRT-only and both-on for exact
cross-component source scope after separate DIRT qualification. Actual
same-source dry grass close oblique patch at (32,56) and actual crest grassy
class8; genuine mapped wet grass22 control, actual DIRT control and beyond14m
control; five literal center/corner terrain mesh rays, actual view cosine
and source mask; near positive actual native texture detail and moving
camera no shimmer or floating geometry artifacts. Actual physical source,
mesh, actor and camera pose and light equality. Editorial acceptance
requires actual visually better ground; no photoreal/public/deployment claim.
