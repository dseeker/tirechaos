# Experimental Schlern forest material calibration

`--dolomite-survey-forest-density --dolomite-survey-forest-light` enables an independent material-only candidate on the opt-in surveyed forest field. Without `--dolomite-survey-forest-light`, the existing dense forest uses its original materials, with identical models and placement. No terrain, sky, sun, colliders, physical tree geometry, target, or gameplay changes.

## Diagnosis

The actual 07 east-valley native view showed nearly black needle crowns; the actual 01 distant view showed low-resolution stippled tree silhouettes. The genuine source spruce needle alpha-covered texels have approximately RGB 32/54/30 (sRGB median); the previous source and per-tree material multipliers darken them further. Source foliage uses flat alpha cards, not solid needles, and the distant source atlas has four 128×256 views. A direct normal on one flat card plus low indirect fill is insufficient for the visual crown volume. Fine alpha minification can discard needles, especially the sparse pine atlas at a small footprint.

## Candidate

- Same existing CC0 source texture, needle normal, UVs, actual material alpha and preserved-coverage mips, all genuine source geometry unchanged.
- Calibrated source reflectance using consistent linear/sRGB handling; lift low-mid source values, keep source detail, hue, per-tree color variation.
- Actual authored normal map detail retained at reduced strength, blended with an outward normal approximating three-dimensional crown shape. Two-sided diffuse response and bounded back-facing needle transmission depend on the actual world lights and shadow attenuation. A weak, bounded material-local unresolved-bounce approximation prevents crushed shadows without editing global sky/sun settings.
- Alpha scissor and alpha-to-coverage when MSAA is enabled; small derivative-scaled cutoff adjustment at minified footprints. Far actual four source views retained; derivatives bounded to avoid cross-column mip bleed and rounded crown normals replace uniform camera-facing card shading.
- Switchable by swapping only materials on the retained actual meshes; no mesh reallocation needed for matched views. Both near and middle actual trunks retain original bark materials and identical geometry.

Godot shader references: [Spatial shaders](https://docs.godotengine.org/en/4.7/tutorials/shaders/shader_reference/spatial_shader.html) for light processor, normal map, ATTENUATION, ALPHA_ANTIALIASING_EDGE; [3D antialiasing](https://docs.godotengine.org/en/latest/tutorials/3d/3d_antialiasing.html) for alpha-to-coverage and MSAA. Web MSAA may be off; alpha test and preserved coverage mips remain the fallback.

## Evidence and gate

`tests/dolomite_dense_forest_light_qa.gd`: actual imported mature source models, 10/10 headless source checks; both species and all three render tiers retain exact vertex/UV/normal/index/trunk array SHA256, exact original source albedo/normal/alpha-mip texture references, and exact original material references can be restored. Actual near meshes 14,282/11,450 faces, middle 3,402/2,556, actual trunks 1,032/864 and far 2 per tree. CPU resource QA **does not** prove shader compilation or visual quality.

`tests/dolomite_dense_forest_light_views.gd`: actual same stage, terrain, camera, forest placement, renderer and exposure, only switch forest material. Uses the known independent 01 wide and 07/08 close geography. Native shader compilation and matched visual acceptance are required before enabling this candidate by default.
