# Tire garage customization: collectible art and functional fitting track

**Owner playtest decision, 25 December 2026.** The current fifteen tires have different real scale and tread, but the neutral-looking garage thumbnails are too visually similar. Make the collection something players are excited to unlock. This is a new feature track, not a feature already available in v0.3.0-preview.

## Design contract

- Stock remains natural charcoal rubber with physically accurate tread, hollow opening and scaled carcass. Color is restrained: a machined-looking sidewall detail, slim bead-adjacent ring, elegant lettering, stripes or painted geometric motifs, never a solid recolor of the tread.
- Each of the 15 tire classes gets a recognizable graphic signature and two earned livery variants beyond stock (style levels 0, 1, 2). Suggested art direction: bicycles use bold but slender sporting graphics; wheelbarrow uses utility orange/cream; motorcycle uses competition red; mini car has compact playful colors; luxury car has dark graphite/copper; SUV has forest/stone accents; forklift and skid steer industrial yellow/black; heavy truck fleet blue; tractor agricultural green; monster truck vivid racing contrast; quarry loader mineral rust; mining and ultra-mining tires engineered safety yellow with differentiated industrial markings. Art is original, not copied brand marks.
- Collection thumbnails show the signature representative paint even if locked, clearly marked as a preview, while the actual inspected tire starts in stock until a livery is equipped. In the garage, select a tire, switch Stock/Style 1/Style 2, inspect a rotating 3D view, see why a design is locked or earned and equip the selected earned design. The selected livery travels to gameplay, replay and screenshots.
- Unlock liveries with transparent earned achievements, scores/medals or milestones. No paid power, no gate bypass from cosmetic selection. A player may always return to stock. Store selections per tire in the career profile with backwards-compatible validation and defaults; DEV mode can try all cosmetics without editing real career data. Pure looks never change grip, mass, inertia, collision, score or clean-career eligibility.
- Functional fittings are a separate inventory/slot and earned post-mastery/replay feature, with fitting levels 0 (none), 1 and 2. Because style and fitting are independent, every class has nine selectable loadouts; the 15-class catalogue offers 135 possible pairs. Equip both selectors before each run. Explore chain, ice stud, reinforced sidewall/traction lugs and other class-appropriate fictional game fittings. Show tasteful visible attachments; fit-to-tire and surface modifiers must be bounded and independently tested. A chain adds real simulated mass and rotational inertia, changes rolling resistance and surface-dependent traction, and reduces rebound through restitution; ice studs trade dry handling for ice traction and may introduce a bounded game contact-hardness/area proxy for breakable targets. Compute effective mass, inertia, friction and restitution in the simulation. No universal damage bonus or arbitrary velocity increase. No live fitting changes during a run, no clean-career advantage, no silently overriding existing tire classes/consumables.

## Acceptance

1. A real rendered side-by-side board of all 15 class thumbnails, plus stock and two selectable styles on representative child bicycle, car, SUV, mining tires at the same camera and light. Recognizable silhouettes, accents and exact nominal scale, neutral stock rubber, no hidden tread or blocked cavity.
2. Actual garage pointer/keyboard flow, correct locked/earned/equip states, no unseen/clipped controls at 720p and 1080p, neutral studio lighting and native/Web compatibility.
3. Save/reload/migration of legitimate unlocked designs; unknown IDs ignored safely; fresh save only stock; locked equipment never selectable outside explicit test sandbox; no career/progression mutation through DEV previews.
4. Actual gameplay shows equipped livery on same tire geometry; stock/equipped physics properties bit-equivalent. No meaningful performance regression from bounded visual attachment counts and material caching.
5. For functional fittings, independent actual solver/contact tests, constraints/eligibility and surface-appropriate changes, no arbitrary force/score injections. Verify replay or sandbox, never treat preview fixtures as a real career completion.
6. Final feature only advertised in the release and press kit after integrated source, actual captures and native/Web gameplay/QA gates pass. A class color concept or screenshot mockup is not an implemented in-game skin.

## Version placement

- **v0.5**: class art and stock/two livery asset system.
- **v0.6**: earned cosmetic progression and separate post-mastery equipment catalog, physics differentiation with evidence.
- **v0.7**: polished garage preview/equip flow, complete input/accessibility and persistence.

The v0.3.1 corrective preview remains deliberately separate from this WIP feature track.
