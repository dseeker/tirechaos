# Tire Chaos: cinematic gameplay trailer and press kit

**Owner's revised brief (25–27 December 2026).** The first cut's editing/music/branding were liked, but the footage was too distant, too passive and overrepresented starting positions. This is a new capture production, not a recut of weak clips. Do not mark the trailer complete before it contains actual, spectacular game footage. Keep actual game captures separate from illustrative marketing cover art.

## Capture method

- Freeze a source commit; record the exact renderer, camera, environment, tire class/loadout, initial pose/velocity, seed, gameplay trace and actual effect events with each take. Use a developer-only capture scene or harness, not a normal career save. Do not distribute capture setup as a player cheat or award career unlocks.
- Staged starting position and velocity are explicitly allowed: begin in the middle of a descent, airborne or aimed at the next collision (e.g. 100 km/h). All subsequent motion, deformation, breakage, debris, splash and scoring witnesses must come from the actual game engine and real physics. Label staged takes clearly in the media provenance, not as ordinary earned career runs.
- Capture actual HUD-free/native game frames at 1280×720 or higher, target 30fps final output. Offline fixed-step recording is acceptable if game time and engine physics remain correct; do not make a clip from repeated static frames, generated visuals or sped-up loading/menus. Use actual close/follow/drone/orbit and wide camera shots. Avoid clipping the tire or the impact target; frame the action and maintain continuity.
- Write a take log with pass/fail visual review covering framing, camera movement, debris, grounded tracks, snow/mud, lighting, texture quality, exposure and motion. Retake if tire or event is too small, hidden, static, poorly lit or just a menu/launch. A screenshot or passing unit test alone is not footage.

## Minimum shot list

| Take (3–5 seconds each) | Actual engine event and framing |
|---|---|
| Everest freefall | Begin high above genuine steep relief; 100+ km/h where physical trajectory permits, wide to close drone orbit, real spin/wobble, free fall and violent bounce, show terrain scale and airborne motion. |
| Dolomites impact | Actual scan/cliff or rigid rock impact and rebound, tire close enough to read tread and rocky breakup/dust where appropriate. No fabricated source geometry. |
| Chain reaction | High-speed tire hits real staged target cluster; close impact with physical displaced bodies/fragments, dust/chips; 50–80mm orbit and slow-motion release followed by natural motion. |
| Swiss snow | Actual rolling/ski-like spray and visible continuous track or visual compaction, close ground follow, then wider view. |
| Water skip | Actual tire enters a shallow source-backed pond, spray and continued roll, 50mm side or low waterline shot. |
| Caldera heat | Actual lava bubbling and contact heat/smoke/vapor on the tire; clear physical movement, no flat texture-only frame and no invented fire. |
| Avalanche | High viewpoint into 100+ actual physical tires, early acceleration, bumps/tumbling then impact chaos; manual/drone camera with stable continuity (no camera hijacking). |
| Trials | Real Bowling strike or collision plus one visually impressive alternative such as a staged Ring Toss or actual domino cascade; close angle and visible actual event. |
| Garage & stage selection | Brief actual rendered tire selection, contrasting realistic tires, stage thumbnails or travel montage; do not imply locked assets are earned. |

Prioritize compelling events over forcing every take into one short edit. Keep all strong takes as separate 3–5 second MP4s for press use. Final cut should preserve the earlier successful branded intro/outro and pacing, with a much stronger hook in the first few seconds. Aim for the prior approved ~27.4s pacing, or an intentional 20–55s cut when stronger footage warrants it. Seven strong takes is ideal; five or six may pass only with all five core event categories (Everest, physical impact, environmental surface, Avalanche, trial) and explicit reviewed omissions. Never insert filler merely to reach seven. Maintain brief, legible titles; actual world audio mixed under original or properly authorized music. Never use distinctive copyrighted music or external soundtrack without user-provided/authorized material.

## Deliverables and acceptance

- One edited 720p or better MP4 (H.264/AAC, web playable) plus individual 3–5s clips and 6–10 high-resolution authentic PNG/WebP gameplay and menu stills; original versioned cover/header art and concise marketing title, description, platform/play links.
- Check decoded video duration/resolution/frame rate, motion continuity, no substantial duplicate frames, soundtrack/audio clipping and synchronized hits. View representative start/event/end frames for each take and at least one full decoded pass; reject low-value footage.
- Include manifest with source commit, renderer, actual vs staged gameplay, every take's settings, trace event, licenses/music provenance. Desktop Forward+ is visual target; identify actual software-rendered/Compatibility captures honestly, no hardware performance claim.
- Deliver via GitHub press/release assets or appropriate Library attachments, without silently overwriting the first montage. Do not advertise a WIP branch feature as included in currently available public version. Native source and gameplay capture may remain local/offline until all relevant rights and actual proof are verified.

**Every published version now requires its own showcase refresh.** Release verification starts the exact-version raw capture lane and records the pending state; the [release showcase workflow](RELEASE-SHOWCASE-WORKFLOW.md) assembles only reviewed current-version footage and retains a separate final decoded editorial/rights gate. The media refresh is mandatory as a parallel release deliverable, not a condition that blocks unrelated verified game patches. Missing spectacular footage remains explicitly pending, with historical marketing footage labeled as earlier versions. A new release must never silently reuse stale gameplay or mark a missing video complete.

### Exact version media state (held source review)

The published v0.4.5 refresh remains editorial pending with no accepted complete cut. Proposed v0.4.6 formal preview 440c9b90f74aeed8bd1e540b7c3cb5632999c4ed (corrected formal preview #74 / 52573358846) is not published yet and has no accepted release-matched captures. Native suites 308/308, 9,819 assertions and 100 trace checks independently green at this source-review snapshot; Web and platform gates remain pending. Existing game release gates are unchanged. Track versioned acceptance independently in [release showcase status](RELEASE-SHOWCASE-STATUS.json). Mandatory current-release workflow does not equate technical gameplay release success with visually/editorially accepted footage. Every new exact published tag needs its own real scene/camera/effect samples, review and re-edit; always visibly pending if the version lacks a qualified source adapter or footage. Do not use prior footage under a new version label.
