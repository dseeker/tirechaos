# Irish physical bank eligibility (held review)

Optional, default OFF: `--irish-meadow-bank-eligibility-review`.
Requires the existing natural damp bank material and its physical water
prerequisites. Explicit OFF wins. No new texture asset, sampler, collision,
scoring or camera change.

The prior native bank review was strictly red: nine damp samples were
actually wet, over 4,000 dry samples exceeded the required 3.5 m reach.
Do not relabel that result. The new conservative visual mask queries the
current actual physical surface and water site at 0.5 m spacing, samples
three ponds and actual main/tributary ribbons, and erodes eligibility
away from the wet edge by the interpolation cell diagonal plus margin.
It packs compact tiles into the existing weight atlas, retains its sampler
and fails closed if the source cannot be built. Only actual dry neighboring
ground with appropriate rise is eligible.

Independent source proof: 108,009 posts, 25,923 wet, 6,208 eligible dry
posts. All five physical sites represented. On the existing 188,571
interpolated validation domain, 16,299 eligible dry points, zero wet
leaks and zero positives beyond 3.5 m; max measured 2.795 m. The
build-local canonical per-water-site/per-x cache reduces actual level
queries from 25,923 to 1,777 with identical mask bytes. No performance
claim for physical hardware.

The actual Godot full import, script parser and integrated 234-check
flag registry passed. Native and Compatibility raster proof, exact
outside/stock and saved OFF, plus editorial visual acceptance remain
pending. No release or default feature activation implied.
