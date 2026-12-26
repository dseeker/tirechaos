# Original cosmetic tire liveries (WIP)
Three states per actual career class: **Stock (0), Custom (1), Elite (2)**.
15 classes × 3 states, 30 original premium patterns. No physics adjustment,
functional fitting, tire entitlement, powerup, collision, geometry, mass,
compound or score changes. No real manufacturer marks or product images.

Design reasoning: real tires use sidewall markings to convey identity and
application. Colored sidewall bands on motorsport tires and restrained
bicycle sidewall stripes informed the visual vocabulary; industrial
designs use generic high-visibility color pairs, not actual safety or
certification markings. All color palettes, labels, technical ticks,
chevrons and printed stripes are original fictional artwork. References
for general visual convention only (no artwork copied):
- [Schwalbe 2022 bicycle tire catalog](https://www.schwalbe.com/media/d4/79/d1/1631009549/Bike_Catalogue_2022.pdf#page=16) — sidewall color bands.
- [Pirelli motorsport technical overview](https://www.pirelli.com/tyres/en-gb/motorsport/car/formula-1) — color-coded sidewall identification.
- [Michelin commercial truck tire basics](https://business.michelinman.com/tips-advice/truck/truck-bus-tire-basics) — sidewall markings and intended application.

`designs.json` is the generator input (two patterns per career ID).
`tools/build_tire_livery_atlas.py` creates a compact original 1024×1920
RGB mask atlas: 30 rows, each 1024×64, RGB channels = primary/secondary/
lettering masks. Pillow and standard DejaVu Sans Bold text, no externally
downloaded texture or logo. Masks have 3 pixel row gutters, blank zones
around the real bead/crown, and limited 15.85–24.42% tile coverage.
The same physical tire profile, crown relief, actual scanned rubber
albedo/normal/roughness and contact deformation are retained. The shader
uses undeformed local radial/axial/angle coordinates to keep art attached
to deforming rubber; crown/liner/axial masks prevent color over the tread
or inside the opening. Soil, snow pickup and thermal charring remain
downstream in the existing shader. The explicit WIP stock treatment
neutralizes source-scan chroma without erasing measured microtexture,
and the legacy default (no livery argument) remains unchanged.

API: `TireLiveryCatalog.presets(tire_index_or_id)`, `preset(...,design_id)`,
`apply_material(material,...) `, `apply(visual_root,index,design,radius,width)`
and `CareerTireArt.material(spec,design_id)`. Stock resets the existing
material idempotently; no overlay nodes or changes to actual geometry.
`thumbnail_path` exposes only genuinely imported actual source renders
when present. A missing premium image must not be described as actual
colored gameplay art; the garage can use a live real-model preview or
clearly labeled swatch fallback. Actual native baked thumbnails pending
exclusive renderer lane, not fabricated here.

Actual isolated headless QA 7/7: all 15 class IDs, 45 material states,
30 unique source masks/names, atlas bounds and row/color selection,
idempotent stock/invalid fourth state rejection; all actual hollow carcass
mesh hashes, dimensions and compound parameters unchanged. No whole
stage or visual renderer used, no claim native appearance accepted.
