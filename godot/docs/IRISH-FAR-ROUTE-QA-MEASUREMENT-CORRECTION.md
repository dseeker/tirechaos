# Far geomorphology route QA measurement correction — QA only

Original official held run **53009434548**, exact source
2d457804cd274c63cfd53e5214c54b21d665e514 / original QA f8089103b88786fbcd7327c088321ca67d737c4e.
The original red result is not relabeled; no runtime change.

## Observed exact original raw evidence

The original route fixture stored the approved placement pose before the
ordinary visible aim slider changed. Production `descent.gd` aim
value_changed callback rotates the frozen tire and calls
`FreeExplorePlacement.seat_y` to re-seat it vertically. Exact old raw
rows show the same X/Z, precisely 12m/s velocity and submillimetre/small
millimetre-scale actual Y placement-to-launch changes (not injected
motion). Therefore exact equality to the former placement pose was the
wrong comparison in the independent verifier. The new QA records
both the actual legal placement pose and actual frozen post-aim,
pre-launch pose. It independently computes the production
`seat_y` using the real world, current aim and actual stock tire
specification, asserts exact X/Z and actual Y within 50µm (bounded
Vector3 float32 precision), then requires exact post-aim pose equality
on initial solver sample. No new positioning or control workarounds.

Original negative batch1 artifact 18347847638, digest
715be9230936266d03f007c037a745b6b806e225f13c0a0b3d04c9b6a82253ca,
contained genuine stock site8 x1130,z0 route: 68.3304m cumulative
physical path, 32.4238m maximum real horizontal excursion at 6.7s,
198 supported physical terrain samples and 201 actual rays, full
20s run; tire naturally looped back to final displacement4.0515m.
The original minimum final displacement5m criterion incorrectly
classified this genuine looping motion as no meaningful travel.
Positive identical X/Z site8 path104.5413m, final102.7534m, full20s.
Old red retained. A route may validly circle back on undulating
terrain; corrected minimum cumulative actual path10m and actual
maximum horizontal excursion5m, with final displacement still
reported separately. Independent verifier reconstructs sampled
path/excursion from every raw finite solver sample and rejects
motion/time discontinuity. No removal of real physical support,
solver, launch, save integrity, natural terminal or trace requirements.

Independent negative controls explicitly reject stationary and
fabricated path/no excursion, insufficient actual cumulative travel,
horizontal pose tampering or incorrect physical seat Y, and a
teleported high-distance solver sample. Native matched view fixture
unchanged. This is a new separately held QA-only revision, not an
ex post declaration that the original official run was green.
