# Optional Swiss exterior 40 m visual source and measured physical exposure

The existing scenic ring surrounds the 10.24 km square playable national Swiss
terrain, over a 30.72 km square. Its original 160 m grid used two real
Copernicus GLO30 DSM COGs, but discarded much of their source-resolved ridges.
This native-only flag resamples **the same verified source** to projected 40 m
posts (769×769), not interpolated 160 m heights, geometric noise, or invented
mountains. It remains a surface model at near-native spacing, not a higher
resolution national DTM. Source data is generated in an artifact-only build and
must be present locally; there is never a runtime download. Missing/corrupt
source keeps the old ring. Source attribution and exact generated hashes are
included in the artifact.

`--swiss-scenic-40m` enables the new spatially indexed exterior mesh tiles only.
It preserves the exact physical 10 m inner boundary by 10 m fan vertices, the
existing 640 m local datum transition, and the unchanged national exterior 10 m
patch by matching its apron boundary and blending the new outer surface over
160 m outside that boundary. Physical SwissALTI3D meshes, tire, collision,
source-cache streaming, terrain queries, scores and game routes are untouched.
The high resolution national full2m archive is independently opt-in and remains
exact in every matched visual review arm. Distant 40 m geometry adds triangles
only to the exterior non-playable ring and may cost GPU time. No frame-rate or
photorealistic parity claim is made from the CPU Vulkan review.

`--swiss-daylight-exposure` independently opts into the earlier measured physical
native shutter correction, 1/640s → 1/320s at f/8 ISO100 with surveyed cinema
lighting. No ambient/sun/fog changes. The three-arm review fixes all gameplay
and lighting flags and the seven actual camera sites (five from the prior
exposure fixture, two lower flanks from the stage4 diagnostic), isolating
exposure-only and additional real source geometry. Actual Forward+ software
Vulkan frames are not Web or physical GPU performance evidence.

Reference geography for art review, not runtime assets or exact camera-match:
Tiia Monto, [Davos mountain panorama](https://commons.wikimedia.org/wiki/File:Davos_mountain_panorama.jpg),
2020 (CC BY-SA); [Davos - mountains](https://commons.wikimedia.org/wiki/File:Davos_-_mountains.jpg),
2020 (CC BY-SA); [Jakobshorn view to Brämabüel](https://commons.wikimedia.org/wiki/File:Alps_of_Switzerland_Jakobshorn_Davos_%2822905481160%29.jpg), kuhnmi (CC BY 2.0).
Reference photos are not packaged into the game.
