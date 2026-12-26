# Expansion: five longer regional storm arenas

All five maps now have one continuous 230 × 76 m (17,480m²) PBR-material terrain/collider, 3.17× the old 115 × 48m area. This is a staged game-scale expansion, not true-scale geographic maps or AAA asset art. Actual initial release is approximately x=-54m, with different slopes, rises, lateral relief and regional obstacles; object planning spans 87 × 66m in three downstream sections. A subset of the same purchased targets occupies sections 2 and 3, not additional score or free objects. Shape/collider and render share a triangle mesh. Visual-only buildings and exterior props remain outside the reachable physical terrain. The existing factory concrete material, urban street paint, mountain rock/grass, wet-sand drag and cosmic low gravity remain distinct. The budget of 100, 100/300/500 pooled bodies, scored contact/chain/fragment checks and manually selected camera are unchanged. Terrain-aligned picking/grid/ghost, planning key 1/2/3 local focus, WASD pan and scroll zoom enable precise editing across all three sites. C alone changes live view; normal simulation time.

## Actual headless physics evidence (Godot 4.8)

Natural 100-tire dump, no injected collisions, scoring or movement. 65/65 assertions across all five final maps, including physical terrain ray match at four longitudinal sections (within 3cm), actual section arrival, causal barrel bursts, chain reaction, unique target scores and manual camera/time.

| Arena | Real tire arrivals by section | Hits/targets | First → last scored hit, s | Sim result, s | Chains/bursts |
|---|---:|---:|---:|---:|---:|
| Factory | 93/72/54 | 26/31 | 9.02→26.46 | 65.87 | 6/2 |
| Urban | 76/52/46 | 14/26 | 9.91→25.46 | 54.05 | 2/1 |
| Mountain | 49/39/34 | 9/23 | 9.28→21.57 | 53.85 | 2/1 |
| Beach | 70/27/18 | 13/27 | 9.61→24.32 | 95.00 | 4/1 |
| Cosmic | 94/81/71 | 26/30 | 12.27→44.39 | 95.00 | 5/1 |

Actual factory 300-tire dump: 12/12 assertions, 252/131/88 arrivals, 30/31 hits, 9.02→31.44s scored window, result 77.06s, all 300 released. 500-tire dump: 12/12, 368/154/100 arrivals, 28/31 hits, 9.02→31.24s scored window, result 65.87s, all 500 released. Script average 0.43/0.65ms per tick (excludes solver/GPU); wall in fixed-fps headless mode 16.25/19.67s, *not* gameplay FPS.

Existing repeated regional save/result regression 12/12 (two actual urban releases, saved layout and best survived recreation, unplayed region remained without record). Existing normal factory preview, placement/budget, scoring, real fragments, foley and pool reset regression: 32/32. Camera regression: 13/13, 1,800 actual drone frames all framed, maximum camera step 0.222m. Planning shortcut and camera ray fixture: pass; selecting section 3 and projecting terrain point (64m,0) picked the visible snapped grid site (64.5m,0), pan and other shortcut worked. This proof is real headless game simulation, not rendered screenshots/resolution or GPU performance. Beach/cosmic hit their safety cap with actual bodies still moving. Future art and playtest should improve richer authentic visual location models and balance the sustained late-game target density. Heightfield is not a real geographic DEM.

Replay:
`XDG_DATA_HOME=/tmp/storm-qa godot --headless --path . --script tests/avalanche_expanded_regions_qa.gd --fixed-fps 120`
Capacity: add `-- --storm-map=0 --storm-count=300` (or 500). Planner: `tests/avalanche_planning_regions_qa.gd`; existing regression `tests/avalanche_qa.gd` and `tests/avalanche_camera_qa.gd`. All game-run records should use an isolated QA XDG_DATA_HOME.
