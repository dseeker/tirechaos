# Held next integration: controller menu lifecycle and Garage Detail

Direct clean integration basis: exact public v0.4.5-preview production `a03888ca39db3a1d408dfcca55c02ece1f3dced8` (tree `f0dfc23c5b1aea87c94ce9bf847088a9351a5d39`). Runtime blobs are byte-identical to separately reviewed combined source `933af8619a6ad99e27494a5e2dc7587eb4636e80` and the minimal unreferenced runtime tree `42a59f58e6672211a242d4486019c29f52727804`. This is a source-only candidate, not an already-tested new tree or an updated release. No pending studio cyclorama/rubber art, terrain or particle experiments; no changes to workflow, version, title, gameplay, physics, records, exports, Settings registry, InputMap or main. Before enabling or deploying this candidate, run formal preview full production matrix and exported Web actual UI checks on the exact composed tree, not only old proofs.

## Runtime scope: exact immutable blobs

| Path | Production blob | Held integration blob |
|---|---|---|
| godot/scripts/career_garage.gd | 34bef25ec0561a3cf87d83f4244b785aadbcd76b | ea217e9d29e7a327b860c95fa7a15cffd8227c18 |
| godot/scripts/career_garage_studio.gd | 8803cf2d26f55f19e08d8144f98e42cedd7e3d7a | fdc3e81750860e720c5ea615c99ce454069d17bd |
| godot/scripts/controller_menu_review.gd | new | 07dbfaec20d9b659405855c4d36d9987ae866093 |
| godot/scripts/garage_detail_view_review.gd | new | 3d964a717311d0906227fb2ad9e5b14cc7c23e53 |
| godot/scripts/mode_navigation.gd | e3ac5ed2a12ac6786071f57a45e1f9b6bd915053 | 2044246f38f3150874b9d5916324638e273cd9ed |
| godot/scripts/tire_fittings.gd | b396e66ef0acaecc13f90077730d0592e44b4e91 | d66d09c1bda1157cfd934607ea783e86de55b4c0 |
| godot/assets/impact_fx/contact_chips.png.import | d0df3a8f773d4ffc1267204a3cb54470b0f4aaf0 | e2fa88fc85c6b9459a0ccd31320f733e9c3d10f3 |

Six runtime scripts plus tracked Godot import metadata UID. Fitting changes retain authored visual MultiMesh transforms only when explicitly requested by the Garage Studio, otherwise existing geometry and physics stay identical. Existing career/runtime/spec, PlayerSettings, InputMap/project, timing HUD, tire artwork and gameplay shader bytes are unchanged:
- `godot/scripts/career_runtime.gd`: `4a0b311c77ba812e2ab946de1847e0f9106fb6cb`.
- `godot/scripts/player_settings.gd`: `fe514b00ec7df6b58cee1d7a94ea3c79db97e501`.
- `godot/project.godot`: `ea29b8f6ef9dd252b7752f0157e5d4985cf7238f`.
- `godot/scripts/golf_timing_hud.gd`: `36300732b0cf4e58254c660ddecf254607fd32d8`.
- `godot/scripts/career_tire_art.gd`: `df04be240ce197cc0d9d4d7ccc504be1bb25f60b`.
- `godot/shaders/career_tire_preview.gdshader`: `8367d39265ebfe197efa6695cd0d6ea1226eea31`.

## Actual defaults, compatibility and known scope

- Controller A/B top-modal adapter is **default OFF**, independent optional CLI `--controller-menu-review` or source Web query `controller-menu-review=1`; explicit negatives `--no-controller-menu-review` or source query `no-controller-menu-review=1` win. Controller remains held because no physical-controller or actual exported Web proof yet. The default retains released controls (including previously observed 72 blocked controller-only actions across 12 modes); no false claim that those are solved by default. A future intentional default change requires physical hardware/Web and settings review. The previous window-loss/disconnect bug is corrected only in the enabled adapter.
- Garage Detail button stays **default available**, as exact previously qualified source: actual default/negative/local fallback behavior, visible layout and projected geometry passed, plus separate actual native central-arm technical images. Every new inspection opens in **True Scale** at the fixed 46° lens and same ground-relative human eye. Detail explicitly zooms without scaling the physical model; restoring view or choosing another tire restores True Scale. CLI `--no-garage-detail-view-review` or source query `no-garage-detail-view-review=1` disables the new inspection control. The positive request remains compatible, the explicit negative wins. Central ownership suppresses the local duplicate connection only when the optional actual live adapter is present.
- These two candidate controls are intentionally session flags, not newly persisted preference keys. Existing saved settings and their OFF values remain byte-compatible because PlayerSettings and project registry/InputMap are unchanged; no existing saved false value is overwritten. Explicit CLI/Web negatives are preserved exactly. This does **not** claim a new persistent OFF toggle for either control. Actual native physical controller and exported Web behavior still need qualification before a release.

## Evidence incorporated, formal preview still required

The exact controller lifecycle source had 719 actual source assertions, including 18 expected-old audit witnesses. Original independent optional menu review and old Detail proof are retained as historical documents, not full exact-current production test claims. Exact reconstructed combined source subsequently passed official run [52556441874](https://github.com/dseeker/tirechaos/actions/runs/52556441874), 18 arms / 1,329 assertions, actual 15-class geometry and 54 HUD / 18 route witnesses; independent raw report recreated byte-identical. Official [52552426391](https://github.com/dseeker/tirechaos/actions/runs/52552426391) passed actual native CPU Vulkan full Garage UI central-arm technical capture, 38 checks / 14 real PNGs, child Detail readable while fixed eye retained. Native candidate art quality and actual hardware/Web still unqualified. The older composition note's raw-loss warning refers to that historic local run; the later actual hosted replay is independently recorded in [the current evidence](GARAGE-DETAIL-CONTROLLER-COMPOSITION-ACTUAL-1329.md). Existing source-only proof and QA scripts below accompany the runtime to support the upcoming integration preview; no inactive hosted runner shell or hosted review workflow is incorporated.

Controller tests: lifecycle, 12-mode navigation, nested menu, interrupted launch, Free Exploration. Garage tests: composition flags/resolutions, original independent UI positive/negative, actual Studio geometry, fitted support, preview metadata, actual native GUI. The existing official mode route/HUD fixtures remain unchanged and relevant. Re-run the exact 18-arm matrix (recorded in the actual replay proof) and full official preview matrix for the new integration tree, including production gameplay/trace, browser build/playback, native exports and artifact/source identity, before considering publication. Do not equate headless checks or software Vulkan screenshots with user GPU or aesthetic acceptance. No version increment or publication is authorized by this source-only integration.
