# Creator: optional continuous parkland context

Status: isolated source review on exact public `6ec0c924093cedbd232500f708386eab801c0448`, December 28, 2026. **Default OFF; not released.** This only applies to Chaos Creator, not Career, Tire Golf, Avalanche or other modes. The source change is reversible with `--creator-scenic-apron-review` / `--no-creator-scenic-apron-review` (explicit negative wins). The browser may independently request `?creator-scenic-apron-review=1` and force negative with `?no-creator-scenic-apron-review=1`; actual exported browser verification is pending. A future real PlayerSettings registry adapter may expose this source flag; no disconnected settings button is included here.

## Why this change

The actual 24-screen review found Creator's existing editable hill rendered as a yellow rectangular floating slab surrounded by a dark empty lower sky. `_rebuild_terrain` deliberately creates a **66 m × 50 m** physical editor field (`[-12,54] × [-25,25]`) and exact ray-picking/placement bounds. Expanding those collision or placement limits would change the creative game and its saved layouts. The independent alternative retains them and adds only visual context:

- An open rectangular **ring** instead of another floor: shared edge height/normal/UV samples, no faces in the actual field, outer 640 m extensions in each direction, 1,346 × 1,330 m total visual extent. 4,956 indexed vertices / 9,440 triangles in both tested layouts. Restrained broad fictional parkland ridges, not satellite/LiDAR/survey data; the existing playable grade formula is sampled in the field for edge continuity, not extended as a new physical surface.
- Real existing 2K photographic Leafy Grass maps, shared world-material on the field and outside ring; base source unchanged. The optional shader is a variant of already-shipped `trials_outdoor.gdshader` with rotated/detail blend, macro scale, far LOD, vertex tint, and mown editor margin. Existing `trials_sky.gdshader`/photographed Table Mountain pure sky and the ordinary outdoor Trials light/fog workflow prevent the gross yellow clipped appearance and black lower hemisphere seen in local Compatibility. The final distant hue is muted and terrain density increased after viewing actual earlier pastel/faceted results. No general lighting, asset or shader stack replacement.
- Seeded actual Tevy LOD2 silver birch/scots pine meshes via `RegionalMatureTreeArt.mesh_for`, 32 native headless instances / 16 real local Compatibility instances. Independent scenery RNG, actual source transforms/root AABB; each tree root seated on **actual rendered triangles**, with deliberate 4.5 cm burial. The visual grove crown is kept outside the editable region. No extra physics object, area, rigid body, shadow caster or GI contributor.
- Narrow mown boundary guide in the outside shoulder only, visible in the editor and hidden on the actual run to avoid pretending the new visual surface extends the legal editable field. The old editor panel and all input routing are unchanged. Existing mode stop/out-of-bounds, score, model, tire, controls, ray mask, launch/aim/camera and encoded layout behavior are not replaced. The context remains a sibling outside `Terrain`; `Terrain` retains exactly two existing mesh/collider children.

## Existing licensed asset identities (no new download or binary asset)

- Poly Haven **Leafy Grass**, Charlotte Baglioni, CC0, original 2K color/GL normal/roughness as documented in `assets/ASSET-SOURCES.md` and https://polyhaven.com/a/leafy_grass. Local exact SHA-256: albedo `8e1c6d21365d4b89bc5a35ab664da98a78dbc3ab9ba6100474881c8619a5b113`; GL normal `df0cf0ce96e653f033e5b934d5b12995464bda027aa53bd12e329be889aa9f45`; roughness `34e1733bf4064b6950a575ff57e78c8b7ff71b63749eb48a49221bd65de6fb4f`.
- Existing Poly Haven CC0 `table_mountain_1_puresky.hdr` SHA-256 `ced63bc210a2cae807dd6aa6dbad28dd754f6e7caf0b3082da05ba7620fe033a`. This is a genuine pure-sky light/sky image, not a photograph of the fictional hill.
- Tevy [Silver Birch](https://tevy.dev/models/silver-birch) and [Scots Pine](https://tevy.dev/models/scots-pine), pinned v1 CC0 1.0, existing LOD2 converted GLBs and source maps in `assets/models/upland_mature/{silver-birch,scots-pine}/SOURCES.json`. Exact retained GLB SHA-256s `e5d92b119b8a5a09796ff6a41283dcfb109181cecd93871cca9e599a1bc4a1a5` and `9c53b0493b529f873f232e40e70e9a1668acb50be82ab1b8ff689fb0c24c40ab`. These are authored licensed botanical meshes, not geographically surveyed individual trees.

## Actual local verification (Godot 4.8 stable 6b1d9928d, Jolt 120 Hz)

Fresh local profiles; no save or fixture score injection. `creator_scenic_apron_review.gd` loads the actual Creator scene, imports a legal edited layout, gets one legal prop via true camera projection and existing mouse ray path, launches with real Space input, observes actual tire/props, contacts and terminal, and compares actual inside/outside physics rays and collider/mesh hashes. It independently computes root surface seating from actual `ArrayMesh` vertices and indices, not merely the same placement formula. Real physics remains exactly byte-identical across default / active / conflicting negative:

- OFF **17/17**, ON **39/39**, conflicting negative **17/17**; original `tests/chaos_creator.gd` **22/22** each OFF and ON. All five command processes exit zero; no script errors or failed assertions. Existing second actual tire run, saved layout, real crate movement and physical foley checks still pass.
- Exact physical witness SHA-256 `104827d98acce48da2c24b4d148ab81cce773b234bad5968012c62633c2b79cb` over one full `CREATOR_APRON_PHYSICAL` line, **14** ordered sampled real solver rows; same real terminal tick **875** (one actual contact, tire x=55.0589904785, y=.1900827885, z=2.0499997139). Same actual playable mesh/collision face hashes, friction/bounce/layer/mask, editor camera, ray hits/nulls, launch tire mass/pose/linear+angular velocity, props and saved layout, and complete sampled tire/prop transforms, velocities and score states. No new bounds, hit or score paths.
- Both initial and imported meshes have 156 exact shared edge positions, max height error `4.50e-7 m`, max normal-vector difference `8.06e-5`, exact UV and white seam color. All outside Collider/ray/area guards pass. Root seating independently verified against rendered mesh triangles with max error `1.08e-6 m` relative to the intended burial. Camera/editor margin state is verified on actual legal launch and natural terminal.

Reproduce the headless proof (from `godot/`, in fresh separate XDG profiles for all three and the original QA):

```sh
godot --headless --editor --import --quit
godot --headless --fixed-fps 120 --script res://tests/creator_scenic_apron_review.gd > off.log
godot --headless --fixed-fps 120 --script res://tests/creator_scenic_apron_review.gd -- --creator-scenic-apron-review --qa-expect-apron > on.log
godot --headless --fixed-fps 120 --script res://tests/creator_scenic_apron_review.gd -- --creator-scenic-apron-review --no-creator-scenic-apron-review > negative.log
python tests/verify_creator_scenic_apron_review.py --off off.log --on on.log --negative negative.log
godot --headless --fixed-fps 120 --script res://tests/chaos_creator.gd
godot --headless --fixed-fps 120 --script res://tests/chaos_creator.gd -- --creator-scenic-apron-review
```

### Actual local framebuffer evidence (not hardware approval, not Web export)

Local real X11/llvmpipe Compatibility via isolated authenticated Xvfb; 960 × 540 framebuffer, local isolated project using same Web-stage nonphysical light units and disabled TAA, then restored exact original project configuration. Actual scene, same legally imported four props (no fabricated image or concept art); fixed 30fps simulation, same actual Space launch and rolling tick120. Same camera eye/rotation/FOV (editor eye `[4,39,33]`, FOV52; rolling eye `[-.694016,13.39713,3.668181]`, FOV67.379997253418) and actual rolling tire position `[3.069162,12.32702,-.026129]`. Zero rendered script/shader errors; one off-only 6 ObjectDB instance warning at direct test shutdown (normal exit0, no claim of general shutdown fix). Actual GL source texture/detail, editor margin and continued context visible, no margin while rolling. Three negative frame PNG files are **byte-identical** to default.

| Actual capture | Default and explicit negative SHA-256 | Active SHA-256 |
|---|---|---|
| Initial editor | `8463d7e225ec68d1d00f5dd3583d662daad5ffc63b72bee1befa8920b873abb4` | `d4397aad88007b0471ab54dd12e38c8ff0af3acf927e9a389a8bab1f72726b6a` |
| Edited legal layout | `507ae7c30b6dd5c6bf93052e01dd1f189721f730bf6b15a73d638d3cf1ae89b6` | `1a5c37bc8fba1549a0a7bfe391967609ac35a8be2fc885f11be75b45ffd7245f` |
| Actual rolling tick120 | `e574ca95d3183159bb08f8e9889eb72a6e18573b9e39d94fa6e7a44428149148` | `6e69f9c6c45bdb49f7e587432b51b11cf9892d9652055e5f988dfd2d710f973e` |

`tests/creator_scenic_apron_capture.gd` takes the above direct executable scene screenshots using the actual game camera, with `CREATOR_APRON_CAPTURE_OUT` pointing to an existing output directory. Running it with a real renderer, `--resolution 960x540 --fixed-fps 30 --max-fps 30`, yields the matched frames. The local review board uses actual unchanged 960×540 frames arranged side by side; JPEG SHA-256 `1e9c07ec5be26244fe197c1a8f07c195c80d2a8cedb1786d45ace9cfbd898c7c`. Screenshots are evidence, not committed runtime assets.

**Visual critique:** First geometry-only version visibly failed, turning the old yellow slab into an even larger bright yellow sheet; not accepted. The shared grass/sky/light revision resolved that, and root seating/editor margin/distant density/tint iterations addressed visible usability and horizon issues. Current local frames clearly improve the overexposed floating field/horizon but the background is still deliberately sparse and authored rather than photoreal. Distant texture/mountain silhouette, fuller vegetation/shadows, and Creator's developer-like tool UI remain future quality work. Keep this independent opt-in disabled until genuine Forward+ and exported Web review; the local software comparison alone does not establish hardware FPS or exact Web look.

## Next gate, not dispatched here

Match real public Hub → Creator → editor and imported layout → real Space and actual camera mode/terminal, explicit conflicting negative, both native Forward+ and exported Web Compatibility. Capture actual same-state initial, legal edited and rolling frames and exact physical witness; actual Web stable ground shadow system, resource loading, renderer fallback and held native quality/performance need verification. Require no unexpected script/renderer errors, ordinary clean scene departure, legal mouse rays unaffected, no cross-mode registry effect. Do not mix this isolated candidate into a release gate before approval. The next separate world-context lanes should address Golf's existing narrow visual side-strips/slab horizon and Avalanche's large factory slab/empty setting; these are not modified by Creator's source.
