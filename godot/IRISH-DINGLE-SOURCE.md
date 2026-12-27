# Dingle coast | optional native source preview

An experimental **Forward+ desktop-only** Irish route based on real Irish coastal geographic data, genuine licensed surface assets and physically represented source stone geometry. It is not a replacement for the complete original Irish career stage or a claim that the full geographic backdrop is playable.

Launch a desktop build with `-- --irish-dingle-source-world` (e.g. `TireChaos.exe -- --irish-dingle-source-world`). Select the Irish stage in the normal game. Linux uses the same argument; on macOS, pass it to the executable inside the app bundle. For an editor checkout, first run `python3 godot/tools/stage_irish_dingle_native.py --project godot`, then import and run `godot --path godot -- --irish-dingle-source-world`.

The native source pack is restored offline from checksummed committed chunks. Both the imported resources and exact source bytes are verified before the source route is selected. If source data or its required renderer is unavailable, the original route remains available. The Web/Compatibility edition does not download the optional source pack and retains the original Irish route.

The measured play area is limited (roughly 320 m across), with matching source terrain and stone wall colliders. Surrounding geographically observed distant terrain and offshore context are visual only beyond the playable area. The source walls register actual solver contacts once per object; hard impacts can trigger a real score and cinematic sequence, glancing contacts do not. Ordinary rolling dust and impact flecks scale to the tire and contact rather than representing fabricated impacts.

See `IRISH-DINGLE-NOTICE.md` alongside desktop release files, or `source-packs/irish_dingle_v1/NOTICE.md` in the source checkout, for source provenance and attribution. Source-derived confidence masks avoid overlaying local detail where geometry cannot support it. The game still uses authored gameplay objects; this is not a claim that every plant, wall or settlement is a site-specific scan.
