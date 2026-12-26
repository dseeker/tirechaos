# Free exploration / Mountain Atlas (experimental)

Choose **FREE EXPLORATION** from the main mode hub. It opens a distinct `descent_explore.tscn` with a fresh in-memory runtime; it never loads or writes the player's saved career profile. All six career mountain environments and all 15 tire sizes are available, but this mode awards **no career scores, stars, unlocks, mastery or abilities**. The industrial tutorial remains a separate training mode.

1. Select the mountain and load it. The atlas samples the real playable world's height function (not a painted approximation or an extra 3D terrain scene).
2. Select a tire and click a suggested ground point, or use the east/south metre coordinate fields. Zoom up to 16×, centered on the proposed point; arrow keys/D-pad nudge the crosshair. The green ring shows the current staged tire and the copper cross is the proposed release point.
3. Confirm placement. The actual relevant terrain chunks and nearby physical objects are requested, then a Jolt ray checks the ground and a scale-aware cylinder checks clearance. Bounds, water/lava, >42° slope, obstruction, missing collision, and overlap are rejected with an explanation. No tire move occurs while evaluating a point or when canceling. No full-map collision cache is built. No mid-run reposition or tire swap is accepted.
4. Return to the ordinary launch controls, adjust direction and power, and release normally. Changing heading is checked again for physical clearance at release. The tire's path is unconstrained, and all physics/contact/cinematic effects remain existing systems; no synthetic hit, velocity or teleport after release. Existing actual resting/off-map semantics remain. Continue after a run, then F7 / Explore Map again for another release.
5. The ordinary main menu remains available when the atlas is closed. Leaving exploration cancels its in-memory attempt; it cannot grant progress or carry the unrestricted profile to career. Geographic Swiss and Everest stages use their existing scene adapters and map, with a shared mouse/keyboard launch panel also present in Swiss exploration.

## Verification

- `godot --headless --path godot --script res://tests/free_exploration_foundation_qa.gd`: focused actual Jolt fixture, 46 assertions incl read-only profile, all 6 stages/15 tires, exact collision ray+clearance, refusal of invalid/steep/lava/obstructed/running placements, keyboard/controller movement, zoom/cancel, finite interpolated contour geometry, every downsampled tire atlas band, unchanged tire physical specifications, original scene resources. The fixture's flat surface is explicitly not a gameplay screenshot or mountain survey.
- `godot --headless --path godot --script res://tests/career_progress_qa.gd`: original 102 assertions, unchanged career/practice behavior.
- `godot --headless --path godot --script res://tests/free_exploration_live_qa.gd -- --explore-stage=0`: actual scene, actual mode card, validated distant placement through confirm action, actual physical release and movement, failed midrun relocation, return to ordinary career profile. Repeat index 0–5, and use `--v04-world-preview` for opt-in combined geometry. Test stage-index metadata is a fixture selection, not simulated terrain. Native screenshots may use `--capture-dir=...` on a real display, as staged ready/map views, not generated imagery. All six actual stage runs passed, as detailed below. Use isolated `XDG_DATA_HOME`, `XDG_CONFIG_HOME`, and `XDG_CACHE_HOME` for QA. `--explore-seeded-save` creates a blank test profile only when no file exists; the checks compare exact save bytes before and after the actual run.

The atlas is a precision launch-position selector, not a fully roaming player/avatar or a new survey. Presently the map resolution is adaptive display sampling (96×96 height posts plus interpolated isohypses at the selected zoom); it does not change underlying terrain geometry, source accuracy, or collision.

### Actual verification at the development checkpoint

Six independent headless runs passed **81/81 checks** with no GDScript errors; the earlier four stages used compact authored geometry (`--capture-mode --low-quality`), and Swiss/Everest still loaded their actual geographic terrains. No fabricated hit or solver velocity was injected. Relocation distance is the straight 3D distance between the default seat and confirmed physical ground seat.

| Mountain | Actual checks | Relocated from default |
| --- | ---: | ---: |
| Irish Meadows | 13/13 | 193.1 m |
| Highland Run | 14/14, actual stage chooser | 195.1 m |
| Dolomite Descent | 13/13 | 188.9 m |
| Caldera Run | 13/13 | 251.8 m |
| Swiss Alps (10.24 × 10.24 km) | 14/14 | 2,674.7 m |
| Everest (7.68 × 7.68 km) | 14/14 | 4,537.9 m |

A separate real native Compatibility software-rendered 1280×720 capture verified the mode hub, atlas, confirmed tire seat, physical rolling and return to normal career; **14/14** checks passed, including a pre-existing isolated test career save byte-for-byte unchanged. These images preceded the final purely visual atlas/HUD polish and are not a high-end renderer or map-wide art quality benchmark. The final visual polish passed the 46-check focused foundation, including actual finite contour geometry; a matched final native capture is still pending. Full optional v0.4 authored world-preview mode, browser runtime, and controller hardware have not been independently replay-tested here.
