# Swiss daylight: matched hosted Forward+ review

Experimental artifact-only review on `godot/swiss-daylight-review`. Both variants use the exact same surveyed Swiss terrain, photo macro, detailed surface, physical lens/exposure, renderer and quality tier. The only A/B difference is `--surveyed-cinema-lighting`. Five sites match the previous surface review.

Actual CPU Vulkan lavapipe: 480×270, first pose 14 frames for incremental sky cubemap convergence, then four for each additional camera. Not final temporal/hardware quality. Record actual device, draw/primitive counts, source SHA, PNG SHA, camera pose, EV100 and active lighting values. Pair validator requires matched physical source settings and confirms actual SSAO/SSIL/volume profile. Adds display-referred mean/median/p10/p90 and dark-pixel fraction from original PNGs; not measured scene lux, not an artistic score. A different image is not evidence that quality improved.

Editor download checksum pinned; exact isolated GitHub jobs; 35-minute rendering timeout, 55-minute job limit. Both render logs and images retained seven days; final metrics JSON separate artifact. No release, deploy, gameplay, saved profile or Web modification.
