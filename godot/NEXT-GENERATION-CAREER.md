# Next-generation career: real tire progression

Design direction agreed 2026-12-25. This is the next release after the Ireland GPU-review candidate, not an assertion that the current playable roster has changed.

The tire is a bare, hollow carcass, not a tire-and-wheel assembly. Catalog dimensions inform geometry and inertia; unverified masses below are explicitly provisional tuning estimates. Diameter does not have to rise monotonically with mass. Actual grip, compliance, tread, rolling drag, angular inertia and collision energy are independent properties.

| ID | Representative construction | Diameter (m) | Width (m) | Mass (kg) |
|---|---|---:|---:|---:|
| child_bike | 55-305 bicycle | .415 | .055 | .360 |
| adult_bike | 50-559 mountain/touring bike | .659 | .050 | 1.100 |
| wheelbarrow | 4.80/4.00-8 utility | .406 | .117 | 2.177 |
| motorcycle | 120/70 R17 | .600 | .120 | 4.5 (estimate) |
| mini_car | 175/65 R14 | .583 | .175 | 7 (estimate) |
| luxury_car | 225/45 R17 performance car | .635 | .226 | 9.979 |
| suv | 265/70 R17 all-terrain | .805 | .272 | 19.051 |
| forklift | 7.00-12 pneumatic only | .680 (approx) | .190 (approx) | 28 (estimate) |
| skid_steer | 12-16.5 Titan H/E | .844 | .325 | 48.99 |
| heavy_truck | 11 R22.5 Toyo | 1.054 | .282 | 55.338 |
| tractor | Titan AgraEdge 420/85 R28 | 1.405 | .442 | 105.233 |
| monster_truck | 66 x 43-25 | 1.676 | 1.092 | 205 (estimate; 293 with wheel) |
| quarry_loader | Titan 23.5-25 L-4 | 1.717 | .632 | 340.65 |
| mining_truck | Michelin XDR3 27.00 R49 | 2.730 | .730 | 1390 |
| ultra_mining_truck | Michelin XDR2S 59/80 R63 | 4.029 | 1.495 | 4700 |

## Design requirements
- Natural first campaign, six sequential stages; smaller tires precision and larger tires momentum, no powers in initial campaign. First mastery unlock after clean two-star-or-better result on every stage; car and larger tire variants only then. Earned upgrades should be based on medals/achievements, not payments. Smaller tires remain useful for precision and path challenges.
- Skid-steer fits between forklift and truck; three real industrial giants beyond monster become legendary mastery objective rewards, after Everest. Preserve natural gravity and real-scale masses; balance launch inputs and score goals separately. Never silently treat wheel assembly mass as bare tire mass.
- Test all 15 hollow geometries, physical collision envelopes, grip, deformation, tracks, surface contact, water displacement, impulse energy transfer and safe/high-speed continuous collision. Giant tires need wide paths, enlarged obstacle spacing and camera framing; don't merely scale visual meshes. Distinct tire tread and construction, material texture and model detail.
- Ensure exact telemetry, genuine physical scoring, clean vs assisted record separation, versioned migration with legacy records preserved, all modes and UI integration, desktop and browser budgets. No replacement of validated Ireland preview until expanded progression is properly tested.

## Manufacturer source records
- https://www.schwalbe.com/en/Motion-Big-Apple-11159652
- https://www.schwalbe.com/en/Marathon-Plus-11100756
- https://www.carlislebrandtires.com/wp-content/uploads/2019/04/2019_Carlisle_Brand_Catalog.pdf#page=16
- https://www.toyotires.com/tire-finder/vehicle/151975/
- https://www.toyotires.com/tire-finder/size/265-70-r17/
- https://www.titan-intl.com/tires/HE
- https://www.toyotires.com/media/e1fcxsur/2021_commerical_databook_v8.pdf#page=50
- https://europe.titan-intl.com/en/Europe/tires/AGRAEDGE?product=4AE248
- https://www.monsterjam.com/en-ie/monster-jam-101/ (combined tire and wheel weight)
- https://europe.titan-intl.com/-/media/Vol-11-OTR-Tires-Databook-01032024-LOWRES.pdf#page=48
- https://business.michelin.ca/en/tires/michelin-xdr-3
- https://business.michelin.ca/en/tires/michelin-xdr-2-s
- https://www.cat.com/en_US/products/new/equipment/off-highway-trucks/mining-trucks/18093014.html (797F fitment)
