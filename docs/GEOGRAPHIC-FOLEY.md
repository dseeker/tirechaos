# Surveyed mountains: contact Foley

Base 570bf6c. The measured Swiss Alps and Everest scenes lacked the shared
DescentAudio node entirely, despite genuine physical tire, target and pond
events. The new sound-only adapter shares the existing recording bank (19
licensed field recordings, original synthesized fallback, no new music),
12 impact voices, Rolling/Ambience/Impact settings buses and the active
camera's default listener. Route rings continue to use their existing separate
sound service: no duplicate pickup cues.

Actual positive Jolt terrain manifolds select the strongest contact, not
estimated center height. Snow/ice/grass/hard rock and wet water select existing
rolling textures. A short hold tolerates solver gaps; real airborne intervals
mute rolling and leave wind. A minimum 0.15 s flight, normalized real impulse
>=1.2 Ns/kg and 0.45 s cooldown trigger one rubber landing cue. Swiss
existing water entry signal selects splash bank, does not alter skip or force.
Accepted physical target contact uses actual authored wood or hard material;
this is sound only and no additional score/impulse is produced. READY reset
clears transient state and movement audio. Existing stage ambience and mixer
settings remain; no new listener or global audio state.

## Evidence

Godot 4.8 headless production adapter fixture: 13/13. Actual TireDeformableBody
Jolt fall onto a static group-tagged ground body at 120 Hz, 107 actual solver
contact frames, 73 muted-airborne frames, one landing with normalized reported
impulse 3.488 Ns/kg, no repeated resting landing. Subsequent genuine contact
frames exercised powder/ice/hard-rock stream selection (fixture classifies
the contact location; it does not instantiate mountain terrain). Explicit
pond entry and target adapter calls verify exact one splash event and two
material layers. These are configuration/event checks, not a natural Swiss
pond traversal, full-region playthrough, or speaker audition. Both modified
stage scripts also parsed as actual instantiable Godot scripts using exact root
resource paths (temporary external copies substituted adapter path only).

QA: `godot --headless --path godot --script res://tests/geographic_foley_qa.gd`.
Original audio QA now also checks the exact two existing ring streams plus
six original event streams; short pickup clip has its own minimum PCM length.

## Related FX audit scope

Existing ordinary dust uses only bounded alpha billboards (no opaque clumps);
rock strikes keep one-shot rubber flecks. Ordinary track, terrain spray and surface transfer contact filters reference
one stable `world.surface` body, which also owns every streamed collision tile:
these contact checks are valid. However `TireTrail.grid_height` independently
reconstructed legacy 2m triangulation even on 1m dense regional geometry.
The follow-up delegates seating to `world.surface_fx_height`, preserving stock
legacy triangulation while seating newer tracks against the exact physics grid.
Actual Jolt 576 rays on one production 1m tile: old max error 132.70mm, 352
samples exceeded the 18mm seating offset; new max error 0.1101mm. Real
rolling body: 101 grounded frames, 18 persistent trail stamps, none airborne.
This remains cosmetic track shading, not physical terrain deformation.
Swiss actual tarns use penetration-resisting buoyancy and viscous drag and
genuine upward separation for skip; no terminal water gate. Swiss and Everest
snow FX use actual contact impulse, mass, slip and width; bounded powder/ice
emission and persistent visual ruts with raised shoulders, explicitly zero
physical collision displacement. Existing Caldera VFX reads actual lava heat
and contact and keeps pooled smoke/spray/bubbles. This audio patch does not
change any of those physics/VFX or the released Web dust hotfix.
