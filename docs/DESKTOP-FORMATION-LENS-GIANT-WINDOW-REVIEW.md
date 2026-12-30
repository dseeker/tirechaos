# Formation giant fit-window correction (held)

Direct corrected parser source 365c368373af752688d067ec1c9ee890d8da9b74.
Independent actual child READY 4-arm gate green; giant positive 11/12 RED
because no actual >=50mm shallow fitted frame. Original RED retained. Raw
actual 2400-source-step rows show giant radius2.0145m, conservative authored
mesh envelope4.2798128m, valid1971/2400; near681, far571, detail0; actual
max48.49213mm, requested max50.80327mm. Actual low-angle earlier safe
window step641→711: excursion .892→.743, elevation28.177→22.259°,
conservative cap54.868→50.265mm. Original taper delayed the request;
original easing could not reach50 before the cap narrowed.

The same measured optical lobe now retains its outward detail window longer
only if the nominal mid-orbit conservative angular fit is constrained.
Calculate nominal mid cap from existing authored near/far orbit radii and
actual source envelope; continuously blend the lobe fade .64→.83/.90→.97
when nominal cap lies below 64–48mm. Source child nominal110.549mm leaves
the exact original curve; giant48.0559mm yields the expanded lobe.
No new pose, camera movement, manual control, solver update, state,
optical safety threshold, min focal, max focal, hysteresis, or frame gate.
Actual current cap and existing final frustum gates remain unchanged.
Additional read-only telemetry exposes measured nominal cap and blend.

Offline arithmetic on sealed actual source cap rows with the existing
CinematicLens logarithmic focal smoothing predicted child unchanged
71.973mm/381 detail rows and giant52.705mm/~63 rows. This is a prediction
only; actual source READY all four profiles per tire must requalify using
the same existing fixture and strict comparator. No moving route or raster
claim.

Separate unresolved wide-transition issue: 429 giant actual poses had cap
below24mm (invalid existing conservative plan, original fallback 28mm);
318 of these miss at least one conservative cube corner while all centers
remain inside. Neither this optical scheduling correction nor the existing
valid-only framing gate establishes actual giant full-camera fit at all
times. Preserve original raw and report this separate unqualified issue
even if fitted telephoto passes. Do not waive, force a camera reposition,
change asset scale, or claim giant silhouette crop without actual geometry
projection. Actual wider optical-only path is a separate investigation.
