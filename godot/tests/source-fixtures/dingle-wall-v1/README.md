# Authenticated Dingle source wall review fixture (native opt-in only)

Original author: b_nealie, *Stone wall*, Hampton Park, Auckland, New Zealand,
a genuine 181-photo 3DF Zephyr photogrammetry model of a 19th-century
freestanding dry-stone colonial farm boundary. Source:
https://sketchfab.com/3d-models/stone-wall-d5aabbcd896f4e959984b81dbafbdf28

Original license: [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
Original raw GLB, obtained from official Objaverse dataset archive:
https://huggingface.co/datasets/allenai/objaverse/resolve/main/glbs/000-142/d5aabbcd896f4e959984b81dbafbdf28.glb
Original raw SHA256 24440f0bcea6d3b2eb3bd21b1db9d1b118552245cc5705f7c0d1521cf72f47a1.
The original file itself embeds matching source URL, author and CC BY4.0 metadata.

Derivative by Tire Chaos, released as CC BY 4.0 for this source asset.
Changes: select actual existing faces in bounded source wall crop, preserve
the exact original photo JPEG bytes and selected source UVs, transform
original geometry-derived normals and scalar source units to fit the
existing Dingle authored wall interval, bake actual geometric AO with
Blender Cycles 4.3.2 at original UVs, authored matte roughness .87 and .18 AO
strength. The original source image contains baked illumination and is not
a de-lit measured PBR reflectance map. Original wall scan geometry is not
a Dingle survey and original arbitrary scene units are not claimed metres.
No procedural stone meshes or newly painted source imagery.

Concatenate wall.part00 through wall.part08 to reproduce the exact
4,391,588-byte derivative GLB SHA256
ce8973ee9d452c88eb3d9ba025fbd086053e4402434f89aa1f422cc61181e8fe.
The complete provenance and measured crop transform are recorded alongside.
The original licensed archive and derivative verification scripts allow
independent reproduction; a different renderer/version may not reproduce
the identical geometric AO PNG bytes. The committed parts are the exact
reviewed derivative; the raw scan is not redistributed as a separate repo
blob to keep the fixture bounded.

Dingle placement: photo-interpreted existing authored wall segment 3,
cells 31–39 inclusive, exact retained endpoints and measured Dingle
terrain seating. Only the corresponding 18 old convex stone pieces are
removed; existing unrelated stone RNG/positions retained. Exact same
actual source-derived transformed ArrayMesh is used for render and
two-sided Jolt trimesh collision. Native explicit --irish-dingle-source-wall
only, no default/Web change, no release. Missing bad candidate source
falls back to old wall and the strict candidate QA rejects that fallback.

Irish reference images used for visual review only, never source textures:
Adrian Platt, *Stone walls at Coumeenoole*, CC BY-SA 2.0,
https://www.geograph.org.uk/photo/1576977 ; Pam Brophy, *Typical Stone Wall
and Fields*, CC BY-SA 2.0, https://www.geograph.org.uk/photo/17682 .
Source analogue is a different location/geology; no fabricated site-specific
wall stone geometry or imagery.
