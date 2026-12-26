# PLAY-02 / SAVE-01: qualification, repeated score and recovery audit

Base: 9428299. This pass leaves physical material thresholds, hit quotas (3/4/5/6/7/8), stage score/star goals, clean/mastery eligibility, legacy scoring and geographic terrain unchanged.

## Corrected defects

- Duplicate static-target score: a genuine resisted target previously registered one unique physical hit and its small impact reward; a subsequent stronger fracture of that same ID still awarded the full destruction score and combo although the unique hit ledger declined the repeat. Ordinary destruction now pays points/combos/ricochet credit only when the actual unique hit is accepted (moving props already did so). Physical break, ragdoll, impulse, fragments and impact feedback still occur on a later legitimate interaction. Real airborne target contact likewise cannot bypass accepted unique-hit scoring.
- Repeated passive rest bonus: the ordinary next-gen stage already had finite speed PB and distance-challenge points, but the terminal distance reward paid two points per metre again on every identical throw. A correctly rested run now earns only the improvement over the best previously banked rested distance, with the original regional cap and no off-map bonus. A genuinely longer qualifying roll therefore still earns incremental points; a separately started stage/tour resets its own ledger. Valley crossing remains a continuous physical milestone, but its ordinary next-gen 250 points are stage-once. Legacy per-run scoring is unchanged. Swiss/Everest already use the shared finite PB/hit rewards rather than the ordinary terminal distance payment.
- Known-good backup recovery: if the primary V2 save was absent, an existing .previous snapshot was ignored and the loader migrated legacy or created a new profile. The missing-primary case now recovers the actual previous snapshot without rotating it away on repair; malformed or future-version backup is protected as read-only.
- Invalid per-tire cosmetic qualification: a corrupted record with score/medal but zero actual qualifying clears could erroneously grant retroactive liveries. Qualification now requires a valid record of a clear; impossible stored medals are sanitized while actual diagnostic best hits/plays remain. Valid earlier V2 rows without newer hit fields and all legacy migration history remain compatible.
- Geographic score evidence: Swiss now retains a separate exact score-event list beyond its bounded 4,096 diagnostic events, as Everest already did. Both reset this score list when starting a new recordless exploration result session. Geographic ring/ramp points now also enter the same stage score-claim breakdown; they remain non-hit style awards.

## Actual bounded evidence

- Same real Jolt 7.711 kg mini-car, same actual static stone collider and material thresholds. First local 2m/s release: measured approach 15.17 N·s / 14.92 J below 24 N·s / 60 J yield; one resisted hit, 70 points, no fracture. Second local 12m/s release genuinely fractures the stone and leaves seven moving rigid fragments. Baseline 9428299 scored 420 with one hit; corrected scores 70 with the identical physical release/momentum/debris evidence. Actual terminal captured collision energy 89.96 J, above unchanged threshold.
- Three physical supported rest runs in the same bounded flat Jolt fixture; no full mountain claimed: 4m/s initial release, actual distance 3.035776 m, +6 distance PB and 27 total score; identical next throw, +0, still 27; 7m/s initial release, actual distance 5.324010 m, +4 rested PB improvement and 47 total score including speed PB. Actual continuous support/rest 2.0083 s, no hits, no qualified award, recordless DEV. Production _finish and CareerRuntime.finish execute; only full world/HUD/camera construction is skipped. No position or velocity modification after each released run begins.
- Production score/backup ledger pure fixture 26/26, career progression regression 102/102, livery progression 21/21. Actual bounded Jolt duplicate/rest guard 14/14. Browser physical-terminal validator accepted actual three terminal records and rejected four deliberately malformed PB records.
- Actual Swiss and Everest script retention probe 6/6; explicitly synthetic diagnostic records prove retention only, produce no gameplay points/hits/records. Actual shipped DEM triangle local geographic ring fixture 20/20: style breakdown and all 3 ground + 5 aerial physical pickups conserve each 3,280-point total and no hit quota.

## Remaining verification / audit limitations

- Whole natural combined career clears and balance across six stages must be rerun before release. Earlier legitimate first-run points are identical, but repeated identical rested distance no longer accumulates, and previously double-paid resisted destruction no longer pays twice. Do not reduce hit/score goals to make regressions pass.
- Swiss/Everest use their geographic valley-based optional third-star objective, unlike compact legacy water-skip/speed missions; this is existing intended geographic behavior and not changed here. Clarify the player-facing objective and balance separately if needed.
- Legitimate repeated airtime, physical water skips, skill timing and unique-target chain bonuses remain real events; these are not passive identical-distance farming. Review their relative balance using natural play rather than removing legitimate effects without evidence.
- Full scene navigation and restart/replay UI matrix remains separately queued. Score ledger is stage-local and remains retained through automatic READY and refilled volleys; a fresh explicit attempt resets its own score evidence.

Run isolated profile QA:

    godot --headless --path godot --fixed-fps 120 --script tests/career_score_guard_qa.gd
    godot --headless --path godot --fixed-fps 120 --script tests/career_static_duplicate_score_qa.gd -- --low-quality
    godot --headless --path godot --fixed-fps 120 --script tests/geographic_score_retention_qa.gd -- --low-quality

All three are registered in the normal campaign QA; the static guard's actual terminal JSON is independently validated using the browser physical terminal validator.
