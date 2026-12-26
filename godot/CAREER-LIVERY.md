# Career livery customization (WIP)

Every tire has three appearance states: **0 Stock**, **1 Custom**, **2 Elite**. Actual tire class eligibility and mechanical fittings are separate. A fresh profile always uses Stock; a catalog representative thumbnail previews a colorful style and is not an entitlement or the actual equipped design. Inspect any appearance, including locked choices, in one real selected-tire studio. Only an eligible choice can be applied. Browser studio renders a selected frame on change instead of continuous expensive orbit; headless uses actual baked-image fallback.

Each tire earns Custom at 1,100 qualified points, Elite at 2,500 qualified points or a two-star qualified medal; higher milestones also unlock lower appearances. Points sum one best genuine successful clear per distinct mountain from that tire's clean or mastery records, never doubled across modes. Identical repeats, failed runs, insufficient unique hits, free exploration and practice do not earn cosmetics. Existing valid per-tire V2 records retroactively qualify. Existing profiles missing the optional `cosmetics` section remain Stock. The optional key is sanitized on load, rejecting unavailable/unknown designs; profile atomic save/backup and unrelated progression remain unchanged. Practice/read-only sessions hold temporary selections and never persist them; explicit DEV preview is allowed only on a read-only runtime and doesn't confer real entitlements.

The selected livery modifies presentation of the original carcass shader/material only. Descent, scaled tire, Swiss and Everest main tires use the selected appearance. No mass, inertia, traction, score, tire gate or physical collision shape depends on appearance.

## Verification

- `tests/career_livery_progress_qa.gd`: pure real Godot profile qualification fixture passed 21/21, including both milestones, repeated/failed attempts, stage points, practice/explore, independent unlocks, V2 persistence/reload, migration, invalid choice sanitization and mid-run refusal. This is profile logic, not physical gameplay evidence.
- Existing `tests/career_progress_qa.gd` passed 102/102 in the same tiny exact profile source fixture. Real catalog material tests and actual integrated garage/launch UX validation occur separately.
- Actual colorful thumbnail file images are supplied separately by the livery catalog/art pass. Until available, cards explicitly say “Custom color swatch • Preview” and retain real stock tire imagery, not fabricated colored images.
