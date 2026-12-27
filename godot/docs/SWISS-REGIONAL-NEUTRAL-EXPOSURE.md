# Swiss regional neutral daylight exposure, native review only

The actual Forward+ screenshot bracket on two legal rolling source contact poses was captured at branch commit 290465c17dcf75d08b33aea2410d0ceb4eea6073, CI run 52124695189. Sky and TAA settled for 24 render frames, followed by 12 render frames per exposure. Tire pose, velocity, camera and score were exactly fixed for the bracket. Test cards are 6%, 18%, and 65% linear neutral Lambertian reflectances, no specular, collision or score, excluded from clean frames.

| Shutter multiplier | Camera EV100 | 6/18/65% neutral RGB median (approximate 8-bit display) | Scene middle luma |
| --- | --- | --- | --- |
| 1 | 15.32 | 31 / 64 / 127 | 44 |
| 2 | 14.32 | 52 / 99 / 168 | 69 |
| 3.2 | 13.64 | 73 / 129 / 193 | 94 |
| 4 | 13.32 | 85 / 143 / 204 | 107 |

Select ratio 3.2: no measured scene region highlight clipping, visible dark rubber detail, neutral midtone close to expected display level, and the 65% card remains well below white. This is measured exposure calibration, not a claim that the screenshot looks photographic. Geometry and scenery remain separate open improvement work.

The opt-in `--swiss-regional-neutral-exposure` changes the calibrated stage base shutter from 640 to 200 only in the bounded regional physical native stage, leaving Web, source HDR, sun illuminance, AGX, ISO, focal length, aperture, authored Last Light and physics unchanged. It neither grades images nor alters textures.
