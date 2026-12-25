# Combined next-gen career physical catalog + earned mastery gameplay

This is the opt-in development branch, not the current Ireland GPU-review release. Base is the separate next-gen playable branch and 15-class stable-ID career catalog. Merged scale-aware launch seating/framing, physical mass/inertia/solver envelopes, finite prop impact, native catalog screenshots, and equipped mastery mechanics. The original default Descent scene, legacy profile and published release branch remain untouched.

## Semantic integration

- Clean/body-size rules and earned mastery use the same physical collider, annular inertia estimate and support seating. Size Mutator scales the real hollow mesh, bead/wall/tread, mass (cubed) and inertia (fifth power), then reseats against the sampled terrain footprint. Cluster companions use real mass/inertia, actual primary release velocity, independent fitted support seating and the existing Jolt spin cap.
- Actual direct and companion prop impacts obey the same finite aggregate-mass/momentum/translational-energy budget for clean and equipped gameplay. Sticky pickup captures initially stationary mass before the remaining finite debris transfer; local angular momentum is preserved when the effective inertia increases. Companion wildlife uses the actual secondary tire mass, approach velocity, coupled equal/opposite impulse and articulated ragdoll while leaving primary chase camera unaltered. Ordinary secondary legacy fragment-chain effects remain approximate. No claims of calibrated fracture or full soft-body simulation.
- Exactly one earned equip can be locked before first shot of a mastery/practice stage. True stable base tire ID and immutable per-attempt equip snapshot are carried in trace, not legacy numeric tire indices. Clean always has empty power stock, practice cannot award records, regular retry cannot refill consumable or switch size direction. Variants remain passive/once-per-launch as appropriate. All ten effects run through the next-gen scene. The save migration and legendary achievement gates continue to use separate stable IDs and real result records.

## Merged test run (Godot 4.8/Jolt, 120 Hz, headless low graphics)

| Suite | Verified outcome |
|---|---|
| Career progression / migration | 97/97 |
| Physical tire mesh / art | All 15 classes passed |
| Real dynamic catalog physics, heading and framing | 223/223; 18 measured rollout rows match prior measurements within 1e-6 numeric tolerance |
| Finite-mass contact and natural giant Everest run | 21/21 |
| Natural first clean career clear | 22/22, actual score 1199/1100 in five launches, adult bicycle unlocked and Highlands spawned with carried score |
| Mastery scene physics and eligibility | 89/89; all ten actual effects plus stable identity, companion prop/wildlife and Sticky capture conservation |
| Legacy garage/variant scene | 23/23 |
| Legacy campaign consumables/skill physics | 45/45, independent trace validator passed |
| Legacy coupled wildlife | 98/98, independent impulse/orbit validator passed |

**618 explicit assertions, zero failures, plus all 15 mesh-class tests.** Mastery validator: 388 recorded events, 13 verified launch/result pairs, 12 equipped attempts, 11 actually used (spent retry remains identified), one real secondary tire/cow contact, one non-recording practice result. See `mastery-validator.json` and `qa-summary.txt`.

Natural centered 4,700 kg ultra-mining Everest release: 4 m/s initial speed, actual 143.653m elevation loss, 287.843m path, 21.428m/s top speed (77.14km/h), 299,851 N·s peak terrain solver impulse, 11.84m clearance and 3.17s airborne sequence; reached valley and scored 9,032. This is a genuine dynamic unpowered route, not a scripted trajectory; qualification alone was seeded in memory. All catalog, giant and mastery fixtures seed eligibility in memory without claiming organic unlocks. Mastery physics tests stage local approaches and end completed probes through actual runtime without injecting score. Only the first Irish clean career stage was naturally earned in this combined test. Full organic six-stage clean/mastery tour, giant powers' complete balance, hollow deformable collision solver and user's actual GPU environment remain outstanding. Native screenshots in `career-tire-native/` are actual engine art fixtures; they are not game-world native FPS/visual acceptance evidence.

Run the individual commands in adjacent benchmark docs (including `--capture-mode` so userdata is not overwritten) to reproduce. No remote push, release, or legacy save changes. Raw local trace/log artifacts may be packaged separately.
