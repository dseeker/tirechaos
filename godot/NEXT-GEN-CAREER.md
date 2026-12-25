# Next-generation career development profile

**The v0.2 preview launches the fifteen-class career by default.** Run Godot 4.8:

```sh
godot --path godot --editor
godot --path godot
# Explicit scene (same current career):
godot --path godot res://scenes/descent_next_gen.tscn
```

The original ten-tire campaign remains as a legacy regression scene, not the default player experience. The fifteen-type catalog has a separate `user://descent_career_v2.cfg` profile. Historical access/records may migrate read-only but never grant clean medals/mastery. Back up profiles before development testing. The garage can choose eligible stages and modes, inspect all vehicles by nominal bare-carcass mass and dimensions, while preserving the separate legacy regression scene. Tire and one optional earned equip are locked after the first shot of a stage so a multi-shot record cannot mix equipment. Restart to choose again. A three-second real-time result countdown returns to READY without launching. Score, unique physical hits, destroyed targets and locked loadout persist between shots; an exhausted bank refills five launches without recharging powers or erasing score. Explicit R resets the stage. Replay/manual continue/inspection cancel countdown. Each stage requires 3/4/5/6/7/8 unique actual hits plus original score, and a genuinely settled result; zero-hit distance-only scores cannot unlock. Valley crossings are optional once-per-throw milestones, never a finish line. There is no run-length timer; a real map exit fails even after the score goal. The three-second READY countdown starts only after actual rest or boundary failure. Ten-hit/combo/speed/distance challenge bonuses and saved best stage records are visible. See career-hit-progression benchmark. Mastery requires two or more clean stars in each mountain; practice does not award records and does not unlock a locked stage.

### Integrated now
- All fifteen source-linked real-size hollow visual prototypes, authored tread/sidewall details, CC0 scan microtexture.
- True nominal radius/width/mass in Jolt; annular inertia estimate. Collision remains a cylindrical envelope, not a hollow-contact softbody model.
- Per-class game compound/bounce and launch velocity bracket, with calibrated heavyweight releases and displayed SI energy. The launch pose samples terrain under the actual collider footprint. Actual solver contact drives deformation and material transfer. Motion, open terrain, replay, UI and original native audio are reused.
- Relative section-height capped deformation and bead protected shader, close-camera sizing by radius. Mass/energy gates keep direct light tire contacts from destroying a full-size prop on speed alone. All next-gen primary and cluster-companion prop contacts use actual aggregate mass and bounded translational energy, even with equipped powers. Sticky payload capture joins stationary mass inelastically before the remaining debris impulse; attached mass also changes inertia. Thresholds are gameplay prototypes, not measured fracture properties.
- Career begin/finish attempt serial wired to real run outcomes; clean/mastery/practice distinctions and earned-only tire/stage selection; legacy modes unaffected.
- Existing clean stage scoring, actual route and targets preserved rather than awarding synthetic points. All 15 catalog assets are distinct.
- One earned equip in mastery/practice, car and up only: original five variants and five arcade consumables run in the actual next-gen scene, with immutable stable-ID token, one charge per stage for consumables, passive variant per-launch behavior, and no clean-mode powers. Size mutator scales real bead/walls/mass/inertia/art and reseats the collider against the terrain footprint. All ten effects have actual solver/state tests in the miniature descent controller (eligibility fixture, not a played full tour). The geographic Everest stage does not yet support all these equips.

### Not complete
- Full all-stage campaign balancing across the new real mass range, visible giant launch machinery, detailed tiny-tire collisions and AI, final next-gen HUD/3D garage and photoreal native GPU validation remain milestones. Short-contact tests cover all 15; a real centered ultra-mining launch successfully reaches the earlier miniature Everest valley after 143.65m descent; separate [geographic Everest tests](benchmarks/descent/everest-nextgen-stage/README.md) validate its real-scale stage. The fixture injects eligibility only; not a claim of organically earning mastery. The v0.2 career is playable but its art, balance and GPU acceptance remain in development. Geographic Everest’s mastery abilities are not all available in this preview.
- No save validation via simulated medals should be mistaken for physical campaign completion. QA uses live solver and original score rules for the first stage; pure progression tests validate unlock logic independently.
- Collision can still overestimate width/shoulder support; low mass and large mass relative to obstacles require ongoing physical iteration. Child and adult are intentionally small. Actual 15-class launch camera framing is checked; trail, collision and terrain tuning not fully validated across all stages. Secondary ordinary fragment-chain impacts and material fracture retain approximations; powered primary and companion contacts are now finite-mass, but not a full angular fracture solver. The project-default Jolt angular cap (47.124 rad/s) can cause slip on very small fast tires; global legacy limit unchanged.

### Test locally (isolated userdata)
```sh
godot --headless --path godot --editor --import --quit
godot --headless --path godot --script tests/career_progress_qa.gd
godot --headless --path godot --script tests/career_tire_art_qa.gd
godot --headless --path godot --fixed-fps 120 --script tests/career_runtime_qa.gd -- --low-quality --capture-mode
godot --headless --path godot --fixed-fps 120 --script tests/career_catalog_physics_qa.gd -- --low-quality --capture-mode
godot --headless --path godot --fixed-fps 120 --script tests/career_giant_impact_qa.gd -- --low-quality --capture-mode
godot --headless --path godot --fixed-fps 120 --script tests/career_mastery_runtime_qa.gd -- --low-quality --capture-mode --trace=/tmp/mastery.jsonl
python godot/tests/validate_career_mastery.py /tmp/mastery.jsonl --all-effects
```
`--capture-mode` keeps test progress in memory rather than overwriting either profile.

The v0.2 project launches the earned 15-class career by default (including Web export). The original Godot prototype scene is retained as a regression fixture, not a second user-facing campaign. Main Menu/F8 works in every mode; Escape opens pause, and leaving a standalone mode returns to the selected career.
