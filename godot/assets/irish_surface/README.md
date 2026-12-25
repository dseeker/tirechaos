# Irish surface sources (CC0)

All botanical geometry and PBR textures sourced from [Poly Haven](https://polyhaven.com/license), CC0. Sources downloaded via public `https://api.polyhaven.com/files/{id}` metadata; original bytes verified against provider MD5 in [source-hashes.txt](source-hashes.txt). No runtime network, proprietary vegetation library, or generated landscape photograph. Source variants exported at original metre scale:

- [Grass Medium 01](https://polyhaven.com/a/grass_medium_01): six tiny and three taller blade/seed head variants.
- [Grass Medium 02](https://polyhaven.com/a/grass_medium_02): two medium tuft variants.
- [Dandelion 01](https://polyhaven.com/a/dandelion_01): two rosette/flower variants.
- [Shrub 03](https://polyhaven.com/a/shrub_03): two paired-leaf herb/seed spike variants. Generic meadow herb, no unsupported species identification.
- [Leafy Grass](https://polyhaven.com/a/leafy_grass) and [Sparse Grass](https://polyhaven.com/a/sparse_grass): scans of 2m × 2m ground.
- [Grass Path 3](https://polyhaven.com/a/grass_path_3): 1m × 1m compact gravel/soil scan.

Original geometry buffers/accessors are retained unmodified in selected-variant GLBs; source gallery translations removed. Original source color/GL normal/ORM/alpha atlas values copied for opaque texels, nearest-valid padding outside leaf silhouettes, original α preserved. RGB padding derivatives and scalar maps encoded as high-quality JPEG; alpha color PNG lossless. Ground AO and roughness packed red/green into a single texture, 2K; remaining new ground albedo/normal source bytes original.

Reproduce from a directory containing downloaded `{asset}/{asset}.gltf`, `*.bin`, `textures/*`, `alpha.png` and terrain named maps by running project `tools/irish_surface/convert.py` (Pillow, NumPy, SciPy). This script is not required for runtime. Godot mipmap, compression and alpha-coverage import settings retained with each asset; anisotropic sampling, direct correct normal data, no metallic snow/grass.
