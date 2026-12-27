# Career garage visual collection

All fifteen stock PNGs and thirty Custom/Elite PNGs are exact unedited native
Godot renderer readbacks of actual `CareerTireArt.build(spec, 192)` and runtime
livery materials. Display radius normalization applies only to the 294×294 card
framing, never to the physical tire mesh, size, inertia or collision envelope.
Initial actual capture source `2602c54b080077952d591376d1966f46db0e0761`, Forward+ Godot 4.8,
actual CC0 Studio Small 09 HDR, independently verified source workflow
52138376598 artifact 17987762243 SHA-256
`400570def666a03bd46a4c39904bd166b27742a0b290c1fbaf99d04487a3aa21`.
Combined source `c594929bd814cd960112b9b9d1af5214c0c268d9` (V7 exact source shader plus accepted card assets) actual native render run 52143131377, artifact 17988514149, SHA-256 `589bf74a23c989c97e98c426b7302f4dd0b7323db031e792cf728afa07db6fc1`, rebaked precisely five changed classes (tractor, monster truck, quarry loader, mining truck, ultra mining truck) with all three designs. The other ten classes retain exactly the same thirty PNG blobs and original per-image provenance; `combined-card-provenance.json` records every unchanged and changed SHA-256.

The selected measured physical studio exposure is +0.81EV over the too-dark
bracket, avoiding the washed stock +1.74EV bracket. This is accepted interim
card presentation, not a claim that the fifteen classes are photogrammetric scans.
Source photo/HDR credits and derivative terms: `../source_art/NOTICE.md`.

`native-stock-provenance.json` and `livery/native-livery-provenance.json` give every
file source SHA-256, actual renderer, camera framing, physical light units and true
tire radius/width. The native hero uses an isolated live turntable; Web uses the
baked image, and hidden desktop garage viewports stop rendering. Reduced motion
stops the hero orbit and gauge animations. Cards display actual Custom previews
with correct label, and locked preview never changes eligibility or selected tire.

Reproduce from real native actual captures:
```sh
godot --rendering-method forward_plus --rendering-driver vulkan --path godot \
  --script res://tests/tire_livery_thumbnail_views.gd -- \
  --thumbnail-source=<exact-40-char-source-SHA> --capture-dir=/absolute/output
python godot/tools/bake_livery_thumbnails.py /absolute/output --source-sha <same-SHA> \
  --design 0 --require-all --out godot/assets/career_tires/garage
python godot/tools/bake_livery_thumbnails.py /absolute/output --source-sha <same-SHA> \
  --design 1 --design 2 --require-all --out godot/assets/career_tires/garage/livery
```

Actual regression entry points (isolated user data and capture mode):
`career_garage_native_thumbnails_qa.gd` to validate all recorded source PNG hashes,
`career_garage_showroom_qa.gd` for pointer/keyboard, locked design and fitting
flow, and live native capture plus Web public-entry launch/navigation smoke.
