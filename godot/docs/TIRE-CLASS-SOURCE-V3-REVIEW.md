# Game-wide tire visual source audit: three-class giant pass (isolated)
Formal camera base 6ec0c924093cedbd232500f708386eab801c0448; preceding four exact source/card overlay f1db1701f0f60cb32d551137e5a4d36b08dbdce8 composed without changing formal main. Optional --tire-class-source-v3; explicit --no-tire-class-source-v3 restores prior visual path. Current source-only branch is not a release. Existing original livery/fittings and exact dimensions, mass, inertia, unlock, score and actual contact deformation remain unchanged.

## Class audit
The base has 15 authored distinct tread rows and separate nominal size/material definitions. However actual PBR from one Poly Haven Old Tyre scan underlies all. Prior four independent sources work on motorcycle (measured adapted tread geometry), mini/performance (independent crown luminance), heavy highway truck (independent sidewall luminance). Adult bicycle, wheelbarrow and tractor already have individually attributed small real photo proxy residuals, not measured PBR. Eleven remaining classes need class-specific overall source and silhouette validation:
| Class | Nominal | Current independent photo situation / next action |
|---|---|---|
| Child bicycle | 16x2.15 | No suitable exact photo; source genuine juvenile balloon carcass/inner liner and shoulder knob shape. |
| Adult bicycle | 26x2.0 | Ural observed proxy; stronger actual touring profile and distinct liner/source. |
| Wheelbarrow | 4.80/4.00-8 | Existing attributed utility rubber photo; distinguish stiff ribs and small bead; actual photo geometry later. |
| SUV | 265/70R17 | Generic off-road photo proxy; independent all-terrain crown/shoulder source needed. |
| Forklift | 7.50-16 | Generic proxy; actual pneumatic industrial (not solid resilient) source needed. |
| Skid steer | 12-16.5 | Generic proxy; source true rubber-tired skid-steer, not tracked chassis; class-specific bead guard. |
| Tractor | 420/85R28 | Existing photographed agricultural rubber proxy; actual sweep/grain and sidewall validation. |
| Monster truck | 66x43-25 | THIS PASS: independently photographed flotation crown and sidewall, distinct authored round broad meridian; exact real size/mass unchanged. |
| Quarry loader | 23.5-25 | Generic proxy; actual load-bearing loader not haul truck, before applying distinct square shoulder and sidewall. |
| Mining truck | 27.00R49 | THIS PASS: independently photographed weathered giant equipment tread, exact source crop is small; class-specific square meridian. |
| Ultra mining truck | 59/80R63 | THIS PASS: independent real giant crown source, authored massive radial shape. |
Manufacturer size and tread design references remain exact links in reference_profiles.json (not redistributed or copied). Official research: Poly Haven Old Tyre (existing CC0 scan), Artec Motorcycle wheel HD (existing measured geometry), Godot Asset Store Shift advanced vehicle physics MIT (whole vehicle focus, not a visual source or reason to replace actual game physics); Tevy free CC0 forklift and other authored glTF props were inspected as workflows, not adequate photographic bare carcass for this pass. Several available Wikimedia photos ruled out when they were solid tire, tracked skid steer, obscured tread or product marks; do not use unsuitable assets solely for coverage.

## New source and art
Three separate source photos are genuinely different and licensed; independent high-pass rubber detail replaces previous generic photo proxy only in selected classes. Underlying actual shared PBR remains unchanged, so this is not yet a full class-specific PBR scan acquisition. Source images cannot establish true scale/depth or material channels. Distinct original cross-sections use bounded, observed class silhouette proportions, no measured manufacturer contour claim; same outer radius, width, bead seat and sampled independent tread mask. Existing true hollow liner and contact deformation shader remain in place. Real native all-class same-studio garage views, source/camera parity, livery, fittings and actual native and exported Web gameplay before promotion. Old cards are unchanged until actual opt-in card selection/QA has rebaked the new three classes. No marketing claim. Separate registry key tire_class_source_v3, default off and both backends only after validation.
