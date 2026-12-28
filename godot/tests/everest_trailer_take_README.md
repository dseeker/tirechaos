# Everest staged high-impact trailer take (source-only)

**Status:** implementation and parser only, actual rendered video and artistic acceptance pending. Never a completed trailer claim.

This adapts the already-existing `everest_impact_cinematic_qa.gd` real authored geographic target/ledger fixture. The heavy truck tire enters at a developer-staged 100 km/h downward, 8 m plus target/tire clearance above the existing actual target. No contact, score, target, effects or physics signals are fabricated. No career progression is saved; read-only fixture eligibility is used. It is not a natural player run. Everest's current target field may use frozen rigid obstacles; do not imply shattering/displacement if actual footage does not show it. Swiss spray, wood fragment chains and avalanche belong to separate subsequent real takes.

The capture uses local Godot 4.8 editor binary, native Forward+/Vulkan, exact 1280×720 actual viewport, 30 logical fps, 150 distinct actual frame reads after genuine physics release. The game director controls every post-release camera. Hide only HUD/control layers, preserving the actual scene lens overlay and recording its visibility and optical profile per frame. The private source-only developer clock switch in `ImpactCinematic` converts fixed process delta to unscaled camera time, otherwise actual native wall-clock behavior remains unchanged. It cannot be activated by player settings or runtime flags; additionally requires an editor build. This avoids wall-clock CPU render speed distorting the four-second game impact orbit. Godot's official MovieWriter supports deterministic process timing (`--fixed-fps`) but does not itself fix custom wall-clock calculations.

Example future authorized run, new output path and isolated user state, from Godot source checkout (run on appropriate native renderer and sufficient capacity):

```bash
GODOT=/path/to/godot
SOURCE_SHA=$(git rev-parse HEAD)
OUT=/absolute/new/everest-take
XDG_DATA_HOME=/absolute/new/isolated-game-data \
  "$GODOT" --path godot --rendering-method forward_plus --rendering-driver vulkan \
  --resolution 1280x720 --fixed-fps 30 \
  --script tests/everest_trailer_take.gd -- \
  --capture-dir="$OUT" --capture-source-sha="$SOURCE_SHA" \
  --trace=/absolute/new/everest-take-runtime.jsonl --trace-stride=1
```

Optional Godot MovieWriter `--write-movie /absolute/new/everest-raw.avi` before the `--` can also record native audio; it includes startup/warm-up frames, so use the frame sequence/manifest to identify the matching 5 seconds and validate synchronization as a separate task, not by guessing a trim. Do not mix in external music without existing authorized or original soundtrack.

The manifest stores exact source SHA, renderer/device, stage, tire and mass, staged start/velocity, target identity, per-actual-frame camera pose and bounds, spin, speed, terrain clearance, score/physical events (actual solver impulse), snow FX and raw image SHA256. Reject missing or duplicate frames, wrong target, slow/absent actual impact, absent 4-second orbit and resumed normal time, inadequate full/close/paired subject coverage, ground-penetrating camera, or no actual camera angular movement. The screen-space tire bound is intentionally conservative. All generated raw evidence retained on failure if available.

After an actual gate passes, independently review contact/onset/mid-orbit/rebound and end frames plus a full decoded sequence. Reject bland, hidden, distant or stuttering action; acceptance requires real visual taste, not only telemetry. Encode from actual consecutive PNGs (no repeated-frame interpolation):

```bash
ffmpeg -framerate 30 -i "$OUT/frame_%04d.png" -frames:v 150 \
  -c:v libx264 -pix_fmt yuv420p -movflags +faststart "$OUT/take-review-silent.mp4"
ffprobe -v error -show_streams -show_format "$OUT/take-review-silent.mp4"
```

The silent preview is only a visual evidence clip; a separate synced original game audio take/mix is required before press-kit delivery. Capture and clock logic are held outside the current shipping release. Reference: [Godot 4.8 MovieWriter](https://docs.godotengine.org/en/4.8/classes/class_moviewriter.html), [Godot Movie Maker documentation](https://docs.godotengine.org/en/stable/tutorials/animation/creating_movies.html).
