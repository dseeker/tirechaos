# Optional Swiss whole-settlement art pilot
Use `--swiss-village-realist`, default unchanged. Exact base85dfd828.
Actual source: Poly Haven CC0 original 1K JPG diffuse, GL-normal, roughness
weathered plank siding and grassy cobblestone. See original checksum
provenance under assets/terrain/swiss_village_realist/SOURCES.json.
No invented survey detail, new collision obstacles, altered target IDs,
changed existing building footprints, pond routes, or scoring rules.

## Results
- All six settlements verified, 22/22 checks, 41,472 actual cobbled doorstep
  apron render vertices exactly seated on actual terrain +.028m bias,
  2,985 licensed low botanical root placements, 54/54 independent Jolt
  rays exactly matching ground position, no additional collision objects.
  Four resident façade profiles: 16/23/18/16 across 73 house/church sources.
- Original layout hash exactly preserved:
  15d852d98089e2702a17dfade1e4d538a5402d5bd72550fbccb36ccfd7176df5,
  80 existing physical structures and16,371 original tree roots, no invalid.
- Full original natural radial career QA fixed120, 11/11, exact repeated
  baseline path, endpoints, drop, score, hits and camera frame counts.
  One Jolt job-pool warning during concurrent software renderer, no error
  or changed result. Existing 10,291 woodland trees remain unchanged.
- Actual 8+8 matched native Godot Compatibility software OpenGL llvmpipe
  800x450 captures (all six settlements +2 closer church views). Exact
  positions, FOV, same native profile, no new shader errors; all captured
  ground roots native verified. Transient normalized light units restored.
  Existing texture source and physically seated façade variations give small
  visible close improvements, but the wider landscape remains schematic.
  Matched image changes >12/255 affect only 1.30–6.54% pixels depending on
  pose. This is measured change extent, not a visual quality metric.
  Not sufficiently transformed for a production photoreal claim.
  Keep optional unless a stronger asset and visual composition pass is proven.

Reproduce:
`godot --headless --path godot --fixed-fps 120 --script tests/swiss_village_realist_qa.gd -- --swiss-village-realist --swiss-survey-detail`
Native real window: `godot --path godot --rendering-method gl_compatibility --resolution 800x450 --script tests/swiss_village_realist_views.gd -- --swiss-survey-detail --swiss-terrain3d --capture-dir=/tmp/before`; add `--swiss-village-realist` for candidate. No actual GPU benchmark claim.
