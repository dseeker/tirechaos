# Isolated actual Godot4.8/Jolt solver cadence result — held technical GREEN, game still RED

Exact source59ea1437191eb78cd2b4891367aa5cd2b7f34190. Exact script cecc7d18e6f0facc2b3def895e861fb679a59cf5, comparator370cc00ac0773b7770a120f7d323158345eb308b verified Git blob SHA before/after. Minimal dedicated project only, same Jolt120Hz/max8/default gravity9.82 as public440c; no game autoload, production source, camera, score, terrain or assets. Actual local official native Godot `4.8.stable.official.6b1d9928d`, structured engine exact6b1d9928daae3867beddb1110a99468b4b09cf34. Actual headless parser exited0 and all9 scripted fixed-FPS arms exited0, each 720 actual physics callbacks and 719 exact ordered direct solver rows (initial warmup before anchor). No synthetic rows, no best-match alignment, no post-init body mutations. Comparator exited0 for the intended diagnostic proposition, not a released asset or game gate.

| Actual write mode | FPS | Different physical rows vs 120 | First differing tick | Actual cached delta batches | Actual process callbacks | Exact physical SHA256 |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| display-write | 30 | 656/719 | 64 | 0 | 180 | 7ac0668040cf397f73ed9317d04fc9bb976c3f5e7695692ebb4ddf31cccea452 |
| display-write | 60 | 656/719 | 64 | 0 | 360 | ef732134575cbe81fff0febc406d26beb4471ea99305ecfc05482d95dde1d2c4 |
| display-write |120| 0/719 | — | 0 | 720 | d3bf88fac1c4e3c9e5d9b56e95464fa568d479ccbcdd6903a9297f5f5344a0bf |
| physics-write | 30 | 656/719 | 64 | 38 | 180 | 7ac0668040cf397f73ed9317d04fc9bb976c3f5e7695692ebb4ddf31cccea452 |
| physics-write | 60 | 656/719 | 64 | 73 | 360 | ef732134575cbe81fff0febc406d26beb4471ea99305ecfc05482d95dde1d2c4 |
| physics-write |120| 0/719 | — | 0 | 720 | d3bf88fac1c4e3c9e5d9b56e95464fa568d479ccbcdd6903a9297f5f5344a0bf |
| presentation-1x | 30 | 0/719 | — | 0 | 180 | 0d78373d5f1b34da8f129063d5e87a60d280d0223c98c734e725863a1b3db33a |
| presentation-1x | 60 | 0/719 | — | 0 | 360 | 0d78373d5f1b34da8f129063d5e87a60d280d0223c98c734e725863a1b3db33a |
| presentation-1x |120| 0/719 | — | 0 | 720 | 0d78373d5f1b34da8f129063d5e87a60d280d0223c98c734e725863a1b3db33a |

Actual 30/60/120 display and physics setter arms have identical paired per-FPS physical hashes, despite different callback used to write Engine.time_scale. At lower FPS actual same-process batches report differing assigned GDScript scales yet use same callback delta (38/73 batches). This supports prior exact engine source cache diagnosis: moving setter alone does not give a new solver step scale inside render iteration. Exact 1x control fixture's physical state independent of these scheduled frame cadences (actual 719 positions, orientation, linear/angular velocity, contacts count, solver step). This is an isolated native solver test, not evidence that a 1x presentation replay has been implemented, player slowmotion preserved, actual game invariant, actual browser/WASM or iPad qualified, camera cinematic visuals improved, or existing material/shadow RED resolved. No production Engine.time_scale/physics changes, no host, no new engine build. No broad nine-arm real game retest until designed remedy reviewed.

Raw archive retained separately (not committed): 26 members plus manifest, CRC and each SHA256 verified; 1,175,216 bytes, archive SHA256 027b1000482f458eb485035c178b04319bc075fb1531591343e40e29fc2ef714; actual comparator raw summary 11,024 bytes SHA256 c2536943ffb446db260dba002ee4aff662e1f87eb191f6b314da846cd88b6bf7. Original nine JSON, complete run logs, exact source, minimal project, comparator and result preserved. No public binary.
