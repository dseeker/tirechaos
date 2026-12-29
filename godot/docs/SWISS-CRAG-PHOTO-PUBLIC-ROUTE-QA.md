# Optional Swiss crag + orthophoto: stock public route parity

Scope: exact v0.4.5 source a03888ca39db3a1d408dfcca55c02ece1f3dced8. No runtime, terrain-data, scene, scoring, camera, default flags or release pipeline changes. This test is intentionally not registered in the standard suite; schedule three isolated headless processes deliberately with the same imported project and fresh isolated profiles.

The existing optional crag and photo flags are independently implemented in SwissTerrain. The native source-only policy selects 48 of 256 distant tiles to use stride2 (20m) rather than stride4 (40m). It does not change near survey collision. The separate orthophoto supplies source-aligned macro albedo only. Our prior independent native actual rendered comparison, run 52384239839, was visually modest; combined physics parity is the outstanding gate. These checks do not prove native visual or hardware-performance quality.

The actual public exploration fixture is adapted from fbee07f36eadff62a396fd20a179049dfca55522 site7615, whose stock and explicit-negative full survey route evidence at 37db446ac0e089e054786750b47be10f730859d4 matched. Here **no resort catalog experiment is enabled or required**. The target is the same stock chalet crate at source location 2460.71069335938, 4752.4072265625; the same existing hub/Atlas confirmation, heading 90 degrees, heavy-truck tire and 10 m/s keyboard launch are used. No transform, velocity, impulse, scoring or collider edits. Score and save verification are unchanged. The physical observation is bounded to 90 genuine post-contact ticks, not a natural terminal claim.

Exact selected visual flags and actual indexed coarse triangle counts are witnessed: 311,296 stock/explicit-negative and 455,680 combined positive; the active positive orthophoto must be the actual 2048px texture. Actual resident layer-1 ConcavePolygonShape3D faces, world transforms, collision layer-mask and friction/bounce are hashed at READY and the end. Every actual solver row records tire/target transforms, velocities, mass, state, time, score, path, resident coarse/fine keys, actual support-ray physics and hit ledger. Full three-arm exact equality and predecessor stock summary equality (excluding only historical catalog labels) are required; any mismatch yields red. This is native engine headless QA only, not a native renderer or hardware test.

Use separately isolated fresh profiles and pinned Godot 4.8 official:
```bash
# each invocation should have a bounded external wall limit and its own writable XDG profile
godot --headless --path godot --fixed-fps 120 \
  --script res://tests/swiss_crag_photo_public_route_qa.gd -- \
  --execute-swiss-crag-photo-public-route --swiss-survey-detail \
  --crag-photo-arm=stock

# positive arm: add both switches
# --crag-photo-arm=positive --swiss-survey-crags --swiss-photo-macro
# negative arm: explicit negatives win even when positive switches present
# --crag-photo-arm=negative --swiss-survey-crags --swiss-photo-macro --no-swiss-survey-crags --no-swiss-photo-macro
```

Save unmodified stdout/stderr and actual process exit code as `stock.log`, `stock.exit`, etc. Run the independent comparator:
```sh
python3 godot/tools/compare_swiss_crag_photo_public_route.py RAW_DIR \
  godot/docs/qa/swiss_crag_photo_previous_stock.json RAW_DIR/comparison.json
```
The comparator emits raw hashes, complete physical rows, collision witnesses, actual source switches and fail-closed comparison result. Never relabel synthetic comparator tests as gameplay. Retain all red artifacts, including unexpected discrepancies with the predecessor; do not weaken the gate or rerun blindly.

## Actual 29 Dec 2026 result

All three actual headless full-stage runs passed: stock 17/17 (21s), combined positive 18/18 (21s), explicit-negative 17/17 (18s). Fresh pinned 4.8 official import completed in 60s and fixture parse was clean. The only pre-existing source-tree byte delta caused by import was the already-known contact_chips.png.import generated UID metadata, not a runtime source edit. All 114 actual full physical rows per arm are byte-identical after canonical JSON serialization (SHA-256 f7742f45b314ed263e484884bdbf63870d46a2717c548fe4a70a2434026c13e8). Actual 116 resident Jolt shapes at READY and the end have identical face/transform/layer/friction/bounce digest 2e9a6778404f5bcb498da9a9522a434bfd41b66b0e403cf95af17386fa985c40 in all three arms. The stock physical summary exactly matched the previous independently qualified stock route after removing only the old catalog labels. Genuine target contact 52.671154 Ns at 9.916328 m/s, one 440-point base credit, final bounded score 494, 90 supported post-contact ticks, same save. Combined option only changes actual distant indexed triangles 311,296 to 455,680 and binds the 2048×2048 photo; stock and explicit negative match. No final aesthetic acceptance, native rendered result, browser proof, physical GPU, natural terminal, or performance-budget claim. Complete actual solver rows and hashes retained as QA evidence.
