# Fixed human-eye garage hero showroom (isolated review)

The assortment cards intentionally remain individually display-normalized for
legibility; the enlarged live hero does not. This change replaces old hero
orthographic per-class model scale `1/radius` and responsive zoom with a fixed
actual perspective camera at `(0, 1.65, 7.25)` metres above the same floor,
46° vertical FOV, fixed horizontal distance and position, and only vertical
pitch toward the selected tire's actual center. No per-class camera translation,
focal change, zoom, model normalization or physics change. The selected stock
mesh and fitting (if previewed) are supported at actual floor y=0, model scale
`(1,1,1)`, and yaw-only orbit removes the tilted floating impression. Real fixed
one-metre showroom scale marker and 5.2m platform. Small classes are genuinely
small and giant genuinely large; readable normalized cards and factual diameter
remain alongside the live hero. Actual headless engine same 640×640 viewport
reports child OD0.415m/projected41.51px/pitch−11.253°, ultra OD4.029m/projected
417.97px/pitch+2.878°, 10.069× visible projection contrast. All 15 projected
bounds in fixed view, giant fitted tire also fits actual narrow 330×350 viewport
with same camera, and combined fitted support touches y=0. Existing actual
natural launch scale regression remains independent: child/ultra 10.877× visual
contrast in gameplay camera, 13/13 solver scale checks, no physics edits here.

Actual native fixture uses real `CareerGarageStudio`, actual mesh and material,
and identical 640×640 viewport for all 15; direct rendered images and camera
report plus diagnostic background refs measure visible silhouette pixels. The
background references are for measurement only; never presented as gameplay or
marketing. Actual pointer garage flow, clear stock/fitting/locked behavior, true
scale test on Web, and Web public-entry launch/impact/reset targeted smoke are
separate gates. The 45 card image assets are inherited byte-for-byte; no cards
are resized or rebaked in this lane. No main/deploy.
