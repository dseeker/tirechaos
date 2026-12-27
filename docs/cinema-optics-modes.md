# Shared cinematic effect layer across mode controllers

This branch builds on the core cinema optics review (see [technical and visual gates](cinema-optics-review.md)). No existing camera framing, physical lens, score, terrain/collision or player aim is replaced.

- `EverestScaleDirector` already defines focal length, physical DOF, focus, formation, cliff reveal and actual impact orchestration. Swiss and Everest next-generation adapters now attach the same optics pass during **RUNNING** only, retain their authored focus and camera, and expose L / the existing settings. The legacy Everest terrain prototype also uses the same scene optics during a real run. Actual light direction comes from the stage root; terrain-occlusion probes read only the world’s own height/outside-map queries, not hypothetical geography.
- The common adapter reads existing PlayerSettings quality and comfort; native on, Web/Compatibility opt-in, Performance/0%/Reduce motion clear immediately. Headless adapters create no render node.
- The remaining standalone controllers use their original projection and motion; optics are bounded by their real field of view. No new focal length, DOF, camera move or goal targeting is forced. Planning, launch, setup and editor pointer views are kept optically neutral.
- Indoor Bowling/Curling key lights are not solar sources. No flare/dirt there. Several outdoor standalone baseline HDR panoramas have a **known mismatched authored directional key**; require existing verified source alignment metadata before allowing solar flare instead of inventing a sun. Original radial optics remain available. Full tutorial uses its already measured source-light alignment; the compact lab has no solar ghosts.
- Actual mode QA uses genuine player-like launch and C/L action paths. Read-only prior-stage career fixture is explicitly only access for geographic stages. Each before/after pair freezes the same actual position, velocity, camera orientation, score and physical scene; no hit/score/force injection.

Review branch only: native software images are not target-hardware performance, and every new mode still requires actual QA/evidence before promotion.

## Actual native mode QA (27 Dec 2026 UTC)

Exact integrated source `04dc44c0c9d2597ff44f01ef2e7916f16904ec61`, [workflow 52125822171](https://github.com/dseeker/tirechaos/actions/runs/52125822171): policy and regression job green, optics16/16, mode-policy7/7, all 10 exact existing native registries green (668 assertions/2 traces). All six actual native software pair groups green. Every actual physical tire is framed and optical pass visible; 0.725–0.813 m genuine initial motion before camera selection. Actual Swiss stage score75 / Everest54; no general impact-image claim. No sources are facing the camera in these particular shots, so flare/dirt correctly zero. Every paired camera/physical snapshot unchanged, actual L off/on and settings clearing validated. Original unmodified PNG pairs and boards:

| Group | Actual modes | GitHub artifact ID |
| --- | --- | --- |
| Swiss | Swiss Alps nextgen | 17982597261 |
| Everest | Everest nextgen + true-scale prototype | 17983031331 |
| Storm | Avalanche Chaos | 17981904804 |
| Indoor | Bowling, Curling | 17982537652 |
| Advanced | Dizzy Derby, Ring Toss, Tire Golf, Avalanche Artist, Speed Demon | 17983280604 |
| Creator and tutorial | Chaos Creator, Tire Lab full course | 17982781690 |
| Raw physical and policy tests | selected physical and policy gates | 17981669553 |

Do not infer real hardware FPS or final visual quality from software captures; actual scene geometry and physical impact art receive their separate review. No solar ghosts in indoor/unverified HDR-key alignment; physical optics remain camera-specific.
