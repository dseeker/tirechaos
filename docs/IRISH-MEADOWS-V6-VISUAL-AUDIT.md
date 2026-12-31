# Irish Meadows: full-map native visual audit

## Scope

**Editorial verdict: HOLD.** These are 40 actual 1280×720 inspection frames,
not mockups, from held source
`9243cc6ec0f303fc1f1d193326f774a48c72cd5f` in native Forward+ software
Vulkan. They are neither physical Windows GPU screenshots nor final art
approval. All four native shards captured and independently decoded their
actual PNGs and verified SHA-256; the aggregate strict source check is
RED: exactly 40 errors (one per view), all caused by the same 27
strict invalid riparian roots. All other aggregate checks passed. [Actual capture run 53031714223](https://github.com/dseeker/tirechaos/actions/runs/53031714223).
Twenty-four views compare earlier actual source at equivalent geographical
poses; sixteen are explicitly marked current-only.

| Region | Actual improvement | Remaining visual gap |
| --- | --- | --- |
| Opening / READY 00–02 | Grounded 18mm static operator; more nearby objects | Bright stippled uniform short turf, angular ramp, far landscape too empty; HUD still substantial |
| Near pond / brook 03–06 | Previously near-transparent water now reads as reflective surface | Oval pond, sparse short reeds, engineered overly regular river |
| Middle pasture 07–12 | Mapped hedge roots and third pond more evident | Distant repeating material, sparse tree lines, largely uniform shallow hills |
| Close turf and banks 13–17 | Less needle-like grass; reflective ponds and shaded river | Flat broad leaf cards, unnatural hard-wedge lower channel terminal, sparse soft bank coverage |
| Far uplands 18–23 | Actual source terrain and field network present | Almost flat pale horizon, disconnected hedge boundaries, white distant ribbon, minimal overlapping silhouette |
| Fauna 24–25 | Actual butterflies and corvids visible | Small natural scale; art and empty background still look stylized |
| Wide and near relief 26–31 | Real knolls and source hedges visible | Aliased leaf planes/wood stems, clustered grass, smooth silhouette |
| Tributary / bank / hills 32–39 | Actual ford, reflection, rounded alternate bank view, sheep, physical shoulder | Bush obstructs one inspection pose, wider hill forms still too smooth and flat; terminal from other angle still sharp |

The actual first READY mount records eye .682917m and horizontal
2.350866m, camera sphere/ground/framing/line-of-sight true, no tire/HUD
overlap. This is static only, not a proof of moving impact handoff. The
audited source reported 27 invalid actual riparian roots out of 784 under
the strict source gate. Keep that result separate from the successful
image captures. Aggregate artifact 18358521590, SHA-256
`0f8640650e9a9e8ea10f7fbcb328360fcda5b9ba5fdb09a49522b411a4bc3131`, all 40 PNGs identical to their verified originals; no gate waiver.

## Real visual references

- [County Sligo pasture, Anne Burgess](https://commons.wikimedia.org/wiki/File:Grassy_Fields_-_geograph.org.uk_-_8391253.jpg), CC BY-SA 2.0: irregular green close turf and broad mature foliage.
- [Dingle peninsula countryside, Einaz80](https://commons.wikimedia.org/wiki/File:Irish_countryside_in_the_Dingle_peninsula.jpg), CC BY-SA 4.0: layered asymmetric hills, connected dark hedge networks and distinct fields.
- [Deenagh River bank, Humphrey Bolton](https://commons.wikimedia.org/wiki/File:Irises_on_the_banks_of_Deenagh_River,_Killarney_-_geograph.org.uk_-_5944033.jpg), CC BY-SA 2.0: continuous softer shore vegetation and actual dark reflecting water.

These are geographic style targets, not identical survey locations.
The real photographs are not embedded into product assets.

## Next actual iterations

1. Broad underlying geometry: exact new physical-source Dingle field folds
   and hollows (5–12m) protect the original full 160m opening collision tile,
   wetlands and existing OPW 2m native source detail. Then actual legal
   route and matched native evidence; separate distant upland silhouettes
   and early hill profiles.
2. Actual grass, hedges and shore foliage: intact photographed source
   meshes, narrow pasture blades rather than broad card scatter,
   original foliage geometry/atlas, dense actual wet-neighbour roots and
   source-aware dry shore masks.
3. Natural daylight: source-calibrated sky indirect and actual light balance
   with native AgX toe/shoulder; validate matched actual views and physical
   invariance. Compatibility water optical correction has separately passed
   actual staged native GL; browser/device proof remains separate.
4. Opening fun: three genuine immediate physical impacts in current
   default test, authentic low farm props, no fake contacts/points.
5. Grounded cinematic operator: preserve natural lag, safely fit airborne
   tires using temporary physical horizontal stand-off, maintain true
   impact cue and return; strict prior failures remain open.
6. Run full exact desktop/native/browser release gates, fresh in-engine
   showcase and device review; never relabel held footage as released.

No release is promoted from this audit.
