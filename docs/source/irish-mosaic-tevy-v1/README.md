# Irish vegetation source audit (held asset-only)

These 14 runtime glTF files are exact, verified derivatives of official Tevy v1 CC0 assets. Each asset's SOURCES.json pins all three upstream LOD URLs, original SHA-256, source mesh index/position SHA and node transforms, exact derived runtime file hash and texture receipts. Runtime uses source LOD1 and LOD2 only. The provider licenses these as CC0 1.0; see https://creativecommons.org/publicdomain/zero/1.0/ and each provider model page.

Conversion: glTF Transform 4.5.1, Meshoptimizer 0.25.0, Three.js r180 official Basis Universal RGBA32 transcoder, pngjs 7.0.0. We decode source textures and dequantize geometry; verify exact decoded index/position/node transforms before and after writing, preserve all alpha and all nonzero-alpha RGB. Only fully transparent base-color atlas RGB receives source-edge color padding. No AI-derived plant art or altered source silhouette.

Actual isolated Godot 4.8 import checks: 60/60 passed for the exact destination resource paths: actual source triangle count, real meter/root bounds, preserved source surface material/texture, and actual bark-only source wood surfaces where applicable. 14 actual masked source albedo atlases use preserved coverage at the same .5 alpha test threshold. The original source glTF geometry and visible source pixels are not redesigned or upscaled. The test report is attached. This is only asset/import qualification, not an actual game render or physics qualification. These assets add no scene behavior. Mature solid trees must not be used as near noncolliding obstacles.

All original GLBs remain pinned by URL and SHA, not required in the Godot runtime export. Source receipts include original LOD0 although it is not shipped. Source-only trace recorded 2026-12-31.
