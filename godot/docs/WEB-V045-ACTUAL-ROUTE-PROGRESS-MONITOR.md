# Held actual Web route progress monitor on exact current source

Previous held aligned official run 52554962055 captured all actual frames
but failed the separate 300-second first-impact wait before the natural
route loop, with no final status retained. That official RED remains
immutable. No automatic retry or promotion.

On the exact current a038 optional source composition, this narrow
Python-only QA change observes the unchanged original positive score,
unique physical hit and audio condition during the same actual route
polling loop under the original natural 2,700-second wall deadline and
90-second no-physics-progress guard. No independent early 300-second
first-impact timeout that prevents observing the legal long route.
An actual hit/score/audio status sample remains mandatory for a
successful arm. A natural terminal without it is recorded separately
as actual physical terminal/restart evidence, but remains RED.

The actual route state is sampled at the existing five-second poll.
Each bounded compact JSONL row is flushed immediately (maximum1024),
including run/state/tick/distance/score/hits/audio and countdown/return
flags, plus actual elapsed wall time used only for diagnosis. The
full last actual status is retained on every poll and also attempted at
final teardown, even if a timeout occurs; unavailable state is recorded
as unavailable, never invented. Natural physical termination and true
three-second autoREADY checks remain unchanged. The overall terminal
verified flag is set only after those checks plus actual required
impact/audio and independent error/engine checks. A capture RED still
cannot yield a success manifest, regardless of terminal verification.

Independent aggregate verifies original raw hashes and all previous
strict pose/negative PNG/positive geometry and raster rules, and now one
additional raw progress JSONL file binds actual impact and final
countdown samples to the actual status. The raw per-success arm file
set is 126 instead of125, solely due this evidence file. No timing
comparison across machines, no altered gameplay, camera, physics,
scoring, input, saved preferences, or automatic acceptance.

Local synthetic/HTTP/ROI/ordering tests now36/36. The added tests
exercise an impact arriving after the prior 300-second predicate but
inside the full legal route bound, a real countdown without the
required impact remaining unacceptable, and a stalled route with
durable last-status evidence. No actual hosted run from this source.
