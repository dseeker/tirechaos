# Garage showroom hierarchy redesign (development)

Based on actual 4dbde4b native garage evidence at 1280×720. The old 3-column card grid had small beige thumbnails, tiny studio model, many stacked choices, and tightly packed text. It was possible to inspect Stock/Custom/Elite and independent recordless fittings, but the right-column visual hierarchy was weak. A previous capture click failure was caused by the fixture clipping logical 1600×900 coordinates against physical 1280×720 output; the new isolated actual Control test proves the locked fitting02 is clickable and independently previewable. Do not label an unverified capture failure as a game defect.

The candidate:
- Default two-column collection, larger actual image areas, class tier labels/colors, class name prominently displayed with exact size and mass. Three columns on broad logical canvas and one when narrow. Responsive directional focus neighbors match the real column count; boundary focus leads to details tabs. Unknown/missing custom art is honestly identified as Stock image + actual palette swatches until native real-mesh thumbnails have been baked and reviewed.
- Persistent single actual 3D showroom viewport, enlarged from 235 to roughly 350–425 logical px; orthographic product framing uses the same normalized live mesh, adapts to viewport aspect, shows full hollow carcass and pedestal. No physical scale changed and no per-card live viewports; web still renders the existing on-demand showroom only.
- Three real detail tabs (STYLE, FITTING, SPECS). Locked style/fitting buttons remain inspectable; apply gates and independent 0/1/2 choices unchanged. Selecting a fitting preserves livery preview, selecting livery preserves fitting preview, model displays both actual variants; stats tab labels calculated preview quantities. Clear physical class size/mass immediately under name, compact footer for route/mode selection. Equip remains separate and can be reached by real scroll/focus if compact.
- Existing CareerRuntime, catalog, progression, gate and fitting physics functions are untouched. Actual native rendering of 15 Custom and 15 Elite thumbnails and full game showroom comparison are pending exclusive native lane; no claim of colorful baked thumbnails before actual images exist.

Actual lightweight isolated regression (real UI pointer and keyboard, actual read-only runtime, no terrain):
```sh
godot --headless --path godot --fixed-fps 60 --script res://tests/career_garage_showroom_qa.gd
```
Then run the existing `career_customization_ui_qa.gd` gate suite, `career_garage_visual_qa.gd` actual integrated campaign suite when heavy resources allow, and actual native `career_garage_showroom_qa.gd -- --capture-dir=...` for the real Control/3D studio fixture. Fixture screenshots are not full game screens; actual game inventory rerun remains separate. Update full board only from native originals and actual capture manifests.
