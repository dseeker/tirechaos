# Living mountain iteration

Godot 4.8, Jolt, fixed 120 Hz, December 25, 2026. All 246 assertions
passed: playtest 78, campaign 50, living world 29, audio mix 21, controls
19, open world 16, extreme 10, transitions 10, route sweep 8, persistence 5.
13 headless session traces plus one native trace passed the validator.
Campaign cleared all six regions through normal releases and earned the
four original unlocks in order. Opposite ±70° launches explored 62.5m and
70.6m sideways and produced different scores/end points. Swiss natural
summit run reached the lake and skipped three times; Everest natural
summit run hit 24.0m/s and three airtime landings.

The living-world local contact test stages the tire adjacent to a real
moving bird, then actual Jolt stepping and swept relative contact detect
a collision. It earns 300 points once, transfers impulse (12.2 N·s in
native capture), triggers 0.3× hero camera, and the bird recovers in flight.
Animation/paused state/replay restoration verified. The native ready frame
actually shows aim +70° in the campaign; native airborne close-up is a
deliberately staged contact. Both use native Forward+ via software Vulkan
llvmpipe, not generated imagery. Native script logged six ObjectDB instances
at exit; investigate cleanup. Actual GPU frame rate and subjective sound
audition remain untested. Audio is original synthesized foley without music.
Texture assets are CC0 2K photographic scans; animals/birds are authored
prototype meshes requiring high fidelity licensed or custom art.
