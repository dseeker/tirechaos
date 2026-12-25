# Next-generation career state (isolated; NOT in the Ireland GPU-review release)

CareerProgress is a renderer-independent, stable-ID state machine. Its initial standalone state-machine commit is described below; the next-gen opt-in scene now binds the actual catalog, launch/results UI and earned ability physics (see NEXT-GEN-CAREER.md and career-mastery). The existing release scene and saves remain unchanged.

## Career progression

The newer hit-driven integration additionally requires a verified stage-specific unique physical contact quota (see career-hit-progression). This original progression-state architecture is otherwise the same. A clean clear is a finished run ("RUN COMPLETE" or "VALLEY REACHED") reaching the existing stage target. Out-of-map, unstable, overheated and abandoned runs cannot award medals. 2 stars require at least 115% of the target; 3 also require the stage-specific mission. Cleared stages may be revisited to improve medals. Practice is available on reached stages and earned base tires; no career record advancement. Tutorial/lab modes remain independent.

| Base tire ID | Earn conditions |
|---|---|
| child_bike | Initial |
| adult_bike | 1 clear |
| wheelbarrow | 1 clear + 2 portfolio stars, or 2 clears |
| motorcycle | 2 clears + 3 portfolio stars, or 3 clears |
| mini_car | 3 clears |
| luxury_car (Performance Car) | 3 clears + 5 portfolio stars, or 4 clears |
| suv | 4 clears + 6 portfolio stars, or 5 clears |
| forklift | 5 clears |
| skid_steer | 5 clears + 7 portfolio stars, or 6 clears |
| heavy_truck | 5 clears + 9 portfolio stars, or 6 clears |
| tractor | 5 clears + 10 portfolio stars, or 6 clears |
| monster_truck | All six stages at 2+ **clean** stars each |
| quarry_loader | Every mastery stage at 2+ stars |
| mining_truck | 15 mastery stars + a successful 2-star mastery result in Quarry Loader |
| ultra_mining_truck | All 18 mastery stars + a successful 3-star mastery result in Mining Truck |

Strong clean tour tire counts after stages 1–6: 3, 4, 6, 7, 11, 12. Minimum-score tour: tractor earned by summit clear; players replay weak stages clean to qualify for monster/mastery. All fifteen are realistic bare-carcass types, not powered archetypes; dimensions/masses are provided by the independent physical tire catalog (they need not increase monotonically in every axis when changing vehicle type).

Mastery/replay tour opens on all six strong clean medals; starts at Ireland and proceeds sequentially. Quarry loader (~341 kg), mining truck (~1,390 kg) and ultra mining truck (~4,700 kg) are legendary bare-carcass design classes, not instant Everest rewards. The three post-monster tiers are selectable only in mastery/practice; proofs must come from actual completed mastery results with the prescribed tire, never practice or merely collecting stars with another tire. This keeps the clean leaderboard at twelve classes. Physical balance and clearance for such enormous tires need real native playtests after integration. Every clean record stays power-free forever. Only mastery/practice cars (`mini_car` and higher) can equip one **earned** ability, even after mastery; wheelbarrow, both bicycle tires and motorcycle are always ordinary physical tires. No payments, boosts for purchase, or stacking.

| Earned ability | Gate after mastery |
|---|---|
| Time Slow | Starter mastery reward |
| Ghost Tire | 1 mastery star |
| Size Mutator (grow or shrink, one equip) | 3 mastery stars |
| Tire Cluster | 5 mastery stars |
| Magnetize | 7 mastery stars |
| Ice Studs | 3 clean stars or 2 mastery stars on Swiss Alps |
| Flaming | Same on Caldera |
| Sticky | Same on Irish Meadows |
| Spring | Same on Dolomites |
| Rocket | Same on Everest |

Old Ice/Flaming/Sticky/Spring/Rocket unlocks, if migrated from the actual old furthest-stage save, are honoured as variants **only after** clean mastery qualification. The existing original mechanic implementations (TirePowers and CampaignPowerups) must be invoked as effects on a base tire in integration, not by raw legacy tire indices.

## Integration contract

- Catalog must expose the exact keys in `CareerProgress.TIRE_IDS`; stable strings, never legacy integer enum values. Validate catalog compatibility at startup.
- Read `CareerProgress.load_profile()` in normal play; capture/developer sessions use an in-memory instance. Startup/mode/stage menu uses `recommended_stage`, `stage_available`, `available_tires_for_mode`, `tire_gate_text`, `earned_abilities`, `ability_gate_text`. Route all selectors through `select_tire(tire_id,mode)`/`can_equip` rather than visual-only lock disabling. A stored selected legendary ID is valid historically but must fall back when entering clean career. Mode selection cannot skip career gates.
- At launch, call `begin_attempt(stage,tire_id,mode,ability_id)`, require its nonempty verified token, then snapshot ID, spec and effect into the actual run. Restart/leave abandons the token. On actual physics terminal result, pass token, terminal reason, cumulative stage score and mission success to `finish_attempt`. Use returned stars, newly earned IDs and mastery event to drive HUD/trace/next stage. Duplicate/wrong token cannot grant twice.
- A zero/none ability is the empty string. Size Mutator direction is a runtime choice within its one selected equip, not separate entitlement. Runtime activation must re-check the snapshot effect so key bindings and direct calls cannot bypass eligibility. Grant/spend stock rules remain separate from this entitlement module. No special-case powers for base tire index or practice/capture UI.
- Keep existing score, contact, mission and replay tracing; append career mode + stable tire/equip ID + rating and unlock events. Only save real career/mastery progress, not practice/capture. Keep clean and mastery per-tire records distinct.
- New file `user://descent_career_v2.cfg` uses schema 2; legacy `descent_scores.cfg` is read-only and stays byte-identical. Old best score, stage stars, furthest clear, and historical tire entitlements retained. Legacy records can establish stage access and real-base entitlements but cannot counterfeit a powered/clean distinction that wasn't recorded previously. New clean/mastery medals require actual current-score evidence. V2 stores best score/stars by stage, per-tire plays/clears/best, selected stable ID, and original legacy history; backup restores previous valid snapshot if primary is corrupt; unknown future schema blocks writes. Existing trace histories unchanged.

## State-machine QA

Godot 4.8 headless: run `godot --headless --path . --script tests/career_progress_qa.gd` from the Godot directory after standard project import, or copy `scripts/career_progress.gd`, `scripts/career_hit_ledger.gd` and `tests/career_progress_qa.gd` to a minimal test project (no render/asset imports or autoloads needed). It creates uniquely isolated local save fixtures. All **97 assertions** passed in the minimal project on Godot 4.8, including ordinary and strong tours, replay ranking, no practice/power bypass, duplicate/abandoned/failed result handling, simultaneous equip denial, legendary medal and per-tire proof gates (including failed/weak/practice rejections), stable eleven-rung V2 migration to the fifteen-rung ladder, migration/save roundtrip, corrupt primary recovery and refusal to overwrite newer version. These are deterministic progression-state tests, not yet real launch balance evidence; for actual gameplay verification see the next-gen career runtime, catalog physics, giant impact, and mastery benchmarks separately.
