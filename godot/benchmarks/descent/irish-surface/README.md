# Irish physical scenery and photoreal outdoor materials

Controlled local approach fixtures (not autonomous natural course paths) and full authored instance budgets. Source art provenance under assets/irish_surface/README.md.

- 30 anchored scatter-rock hulls, 45 true scanned-wood tree colliders, 18 massed loose rocks/cobbles in Irish Meadows; actual Jolt contacts of 321.37 Ns (reachable previously cosmetic stone), 464.74 Ns (reachable trunk), true motion of a 5.59 kg cobble 1.505 m after contact. Test only positions the real tire and applies launch velocity; collision, motion and telemetry come from ordinary solver. Pause, replay and attempt lifecycle use physical stone transforms; distant landscape and blades do not add solid collision. Collision positions are exactly source-render positions (small rocks are physically seated). Existing fixed boulders now use convex hull from same scaled scan, not oversized spherical collision. Timber landmark boxes outside Ireland match original visual dimensions. Existing Irish dry stone/farm colliders retained. No score injection and no new scoring rule; real contact reports impact telemetry, deflection, stone/wood foley, dust and cinematic highlighting. Actual terrain height, target sites and open map boundary untouched. Fixed placements now independent of graphic quality; small loose cobbles deliberately have sparse seeded placements away from center.
- 10/10 scenery Jolt tests, 16/16 original open-world checks before surface art-only changes.
- Native authored vegetation 105,525 instances, 8,781,443 aggregate source triangles across entire map, 609 spatial batches; conservative launch area sum 2,916,809 triangles / 211 batches including culling margin. Web authored vegetation 10,081 instances, 1,037,391 triangles total, 375 batches; corresponding near budget 205,870 triangles / 78 batches. These are geometric upper estimates, not actual GPU frames or visibility counters. Native/web budget QA 6/6 each; final outdoor art QA 36/36. Irish meadow is permanently no-caster: spatial batches never fade with temporal dither, and every plant smoothly shrinks into the turf between 20–32m desktop and 12–21m web before the conservative 44m/33m cell cutoff. No change to global shadow/AA/lighting settings. Fewer variants per cell while preserving all source geometries across field. Web uses same terrain PBR shader, separate instance density, not a fake flat green fallback.

Reproduce from godot/:
```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script tests/scenery_physics_qa.gd --fixed-fps 120 -- --trace=/tmp/irish-scenery.jsonl --trace-stride=4
godot --headless --path . --script tests/irish_surface_fixture.gd --fixed-fps 120
godot --headless --path . --script tests/irish_surface_fixture.gd --fixed-fps 120 -- --web-budget
```

Actual native GPU scene acceptance pending (isolated X11 display failed to create listening sockets in this environment, no frame saved; fixture script can render compact source-material samples on desktop); no claim of AAA fidelity from source geometry/CPU evidence alone.
