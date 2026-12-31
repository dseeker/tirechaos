# Irish Meadows: first-session landscape and camera revamp

**31 December 2026 — acceptance plan for the desktop-first iteration.**
This is an implementation and review plan, not a claim of released features.

## Design target

Ireland should introduce the whole game as a beautiful, living physics playground. It is not a continuous artificial ramp. A player sees lush irregular pastures, asymmetric rolling hills, small wooded edges, field boundaries that do not block the starter route, shallow ponds and meandering water, birds and butterflies, and varied wildlife. The tire's path is driven by actual gravity, collision geometry, momentum and the chosen launch angle, not scripts, rails or artificial score events. The opening is friendly, but not quiet.

## Workstreams

| Work | Implementation | Acceptance evidence |
|---|---|---|
| Terrain | Retain real underlying regional source and layer coherent authored asymmetrical knolls, hollows, rolling grades, branching swales and meadow/valley transitions across the whole playable map. Make true terrain and collider agree, including between tile seams. | Map-wide elevation/grade audit, cross sections across multiple headings, sampled collision-to-mesh agreement, real traces with speed gains and reductions caused by terrain, distinct endpoints. No single forced corridor. |
| Water | Fit shallow ponds and a meandering brook into real basins; terrain, water surface, shore material and collision/entry queries agree. | Several actual entries and exits, genuine splash/drag, no artificial terminal lake, no hovering water or swimming uphill; screenshots from both sides of the habitat. |
| Ecology | Natural grass variation, layered low vegetation, flowers, hedges and visible animals; believable airborne birds and butterflies, varied positions and movement. Real source assets and attribution; nonphysical ambience is distinct from actual target collision. | Genuine READY and run screenshots at launch and across different map sectors; visible animation and spacing; grass/root alignment; appropriate foliage distance and no abrupt vegetation pop. |
| Early gameplay | Preserve the independently tested 87 additional light-target layout where compatible with terrain and true object clearance. Keep nearby animals, relocate only genuinely blocking early shelters/heavy targets to visible flanks. | Re-run all seven default-power directions with real input and unique solver contacts; untouched default first hit ≤2.5s, ≥2 by 10s; ≥4/7 early and ≥3/7 multiple; meaningful branching, movement duration, speed change and same-hit moving camera. No score or velocity injection. |
| Skate camera | Human crouching eye position follows a damped terrain-aware path, not tire rotation or every vertical bounce. Ground/obstacle envelope checks, natural handheld micro-drift, independent look-ahead and bounded pitch, stable horizon, tire framing and foreground visible. Preserve fixed camera scale across tires. | Real gameplay traces on undulating terrain, launch, impacts and post-bounce: safe clearance, visible ground and tire, no hard cuts or sky-only runs, plausible lag, continuity and actual native images. Test small and very large tires, other modes, manual camera selection and comfort preferences. |

## Whole-map visual review

Capture actual native 1280×720 or higher frames, not generated concept art, across launch, early descent, mid-map, far meadow, pond/brook, hill crests, grass, wildlife, at least three headings and several real camera choices. Match camera pose, renderer, quality and time when comparing before and after. Compare with authentic Irish landscape references, document source provenance and scrutinize silhouette, texture scale, roughness, lighting, foliage, water and visual continuity. Native software rendering is not a claim of performance or quality on the user's GPU.

## Release requirements

- Separate reversible features; explicit saved OFF and CLI negative win. Do not silently downgrade browser or iPad quality.
- Run actual native physics/camera/visual gates, ordinary exported Web entry-point tests and the existing full regression suite; compare stock and negative. Keep failing builds held and preserve newer main security changes.
- An optional feature passing a pure policy test is not runtime qualification. A good screenshot is not by itself proof of a playable level; a green solver trace is not visual approval.
- Package and verify exact released Windows/Linux/Mac and GitHub Pages bytes. Recut version-matched showcase only from genuine reviewed gameplay after release eligibility.
