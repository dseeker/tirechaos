# Native iPadOS full-3D + touch source composition (held)

Status: **source-only** composition of the independently reviewed
native export work and current narrow touch/preference work. No combined
engine/parser/playtest, Mac hosted run, Xcode project/device compile, signed
IPA, actual iPad/Metal runtime or App Store submission has happened in this
composition. Other modes and browser paths remain under qualification.

## Immutable source provenance

* Public v0.4.6-preview base
  `440c9b90f74aeed8bd1e540b7c3cb5632999c4ed`.
* Direct parent held native pipeline
  `bb3566188aefbb2f0bc5e5aa90908df6710ab546`, tree
  `4f4a833d16bb2c0618fe9410dad69ad249a1a406`.
* Exact touch runtime source at
  `3c4fc7aa2193b837d82b3c7935ec0987ffb85644` (includes responsive actions,
  mode hub and deferred registration lifetime correction). Preserve existing
  game route/UI callbacks and source, not a rewrite or a Web branch merge.
* Exact narrow preference runtime from
  `e218a1211b62502367349b20d7f31b55342420f4`: only PlayerSettings and
  TouchPreference provenance are transplanted. The older touch-control code
  on this branch is deliberately excluded. TouchFirstProfile is identical
  between the two branches. Core's PlayerSettings was byte-identical to
  public base (blob fe514b00ec7df6b58cee1d7a94ea3c79db97e501).
* Retain existing experimental registry test expectation updates and the
  focused touch and preference fixtures. Do not copy separate broad
  touch_public_journeys QA-only fixture, unrelated documentation, assets,
  workflow or unqualified Web cancel changes. Their exact branch evidence
  remains available separately.

| Copied path | Source | Exact Git blob | Role |
|---|---|---|---|
| `godot/scripts/advanced_trials.gd` | `3c4fc7aa` | `575a7cfb5792f2d81156480914a14f92f55502b5` | runtime |
| `godot/scripts/avalanche.gd` | `3c4fc7aa` | `2295391e9471742ecd2b1aa3c17688c15ee5abdb` | runtime |
| `godot/scripts/chaos_creator.gd` | `3c4fc7aa` | `5ce71a5f368f1dc6ea6815f1560a4a589e0b1333` | runtime |
| `godot/scripts/descent.gd` | `3c4fc7aa` | `865a9d2514018e5a6399e799e7132ee97bc917c6` | runtime |
| `godot/scripts/everest/everest_nextgen_stage.gd` | `3c4fc7aa` | `bca7a16cf8fa079802505b60c64d59dd58f96ad5` | runtime |
| `godot/scripts/experimental_features.gd` | `3c4fc7aa` | `76cc3f982d410012689d2fa9b88027a24a4ff649` | runtime |
| `godot/scripts/golf_timing_hud.gd` | `3c4fc7aa` | `be27963f9b2374c57303d6ec204a03424088c450` | runtime |
| `godot/scripts/mode_hub.gd` | `3c4fc7aa` | `428ee8e25d34e291a45ded5dc4a39f146bf34f36` | runtime |
| `godot/scripts/mode_navigation.gd` | `3c4fc7aa` | `cc9825fad6a6e1dda4587710a6dcae99a62c7a6e` | runtime |
| `godot/scripts/swiss/swiss_nextgen_stage.gd` | `3c4fc7aa` | `eb8fbb25bb8487cd57e8a86b6092e04404dded84` | runtime |
| `godot/scripts/tire_lab.gd` | `3c4fc7aa` | `6a20e3275fc7977aee35dbb703d4cc453d8a2ce6` | runtime |
| `godot/scripts/tire_trials.gd` | `3c4fc7aa` | `95de3830a453cc8bbe3ddc8b59837489fa054010` | runtime |
| `godot/scripts/touch_first_controls.gd` | `3c4fc7aa` | `1683814bad37c4c78bea84d262029abc34301436` | runtime |
| `godot/scripts/touch_first_profile.gd` | `3c4fc7aa` | `d9436e868f4dda8fc22c3afd01acb8361dc724bb` | runtime |
| `godot/scripts/player_settings.gd` | `e218a121` | `de28e9854f45ed5c86352e33acfa4518240bd7d7` | runtime |
| `godot/scripts/touch_preference_provenance.gd` | `e218a121` | `2b93da9cd560dda102c73b54be7cd06a0a1edb87` | runtime |
| `godot/tests/experimental_features_native_qa.gd` | `3c4fc7aa` | `26584c39796a135993dae7bcb88b8525fb601453` | qa |
| `godot/tests/touch_first_controls_qa.gd` | `3c4fc7aa` | `4b8241459b711a6a660774b30029f88100e60646` | qa |
| `godot/tools/test_experimental_earned_career_web.py` | `3c4fc7aa` | `5b7c0b233c83f7e1b1e31b1a33e9573d312efe9e` | qa |
| `godot/tools/test_experimental_features_web.py` | `3c4fc7aa` | `90ae9e9da1df4479c4b9b63b69c77fdf967b8f1a` | qa |
| `godot/tests/touch_preference_provenance_qa.gd` | `e218a121` | `f694b8aca3f552a550b96f71d2c8049c3590b118` | qa |

Previously observed separate source evidence reported by the QA workstreams:
responsive panel 178/178; lifetime guard 36/36; fresh released-profile career
28/28 strict clean; narrow preference native UI 172/172. These are **not**
combined-source, complete all-mode, actual touchscreen hardware, iOS or
Metal results. Other modes remain in test; do not promote the composition.

## iPad-only feature / fidelity contract

Append only `tc_touch_first` to the held iPad preset's existing
`tc_v04_world_preview` custom feature. Keep the four ordinary Web/desktop
preset sections byte-identical to the public 16,422-byte prefix, SHA256
28d424eaad35afa7cf7e7c3a22ca25db74139506b61d74c358e9f0e00957f54c.
Check native include/exclude/export filters equal existing native macOS;
do not require the iPad-only custom feature string to be identical. No
assets, shader, terrain, physical spec, lighting/graphics quality setting or
old project.godot change. Native stage still explicitly chooses Forward+
mobile-method override and native Metal driver, no Compatibility downgrade
for qualification, original physical-light units, Jolt 120 Hz, original
full assets and ordinary Web GL profile unchanged.

Godot 4.8 exact pinned engine source
[export features split](https://github.com/godotengine/godot/blob/6b1d9928daae3867beddb1110a99468b4b09cf34/editor/export/editor_export_platform.cpp#L788-L795)
and
[exported config custom features](https://github.com/godotengine/godot/blob/6b1d9928daae3867beddb1110a99468b4b09cf34/editor/export/editor_export_platform.cpp#L1731-L1738)
split comma-separated features and carry them into the exported project.
The [iOS exporter](https://github.com/godotengine/godot/blob/6b1d9928daae3867beddb1110a99468b4b09cf34/platform/ios/export/export_plugin.cpp#L72-L88)
accepts native Metal Forward+ and requires platform minimum; keep current
min16 and iPad-only family (numeric 1 => Xcode UIDeviceFamily 2,
[device-family mapping](https://github.com/godotengine/godot/blob/6b1d9928daae3867beddb1110a99468b4b09cf34/platform/ios/export/export_plugin.cpp#L263-L276)).
No assumption a renderer's mere support proves actual performance.

TouchFirstProfile's native default recognizes the explicit feature tag,
not hardware/UA. Existing explicit OFF remains authoritative, profile
inheritance and intentional Restore Defaults use the narrow preference
provenance helper. Initially staged native mouse emulation is the fallback
when touch is disabled; the active touch controller captures actual direct
ScreenTouch/Drag, disables duplicate mouse/touch emulation and restores
original setting when retired. No saved user state is forcibly reset.
iPad orientation enum 4 requests **sensor landscape**, both landscape
rotations. Safe areas, split/resizable window and interrupted gesture
handling remain actual device acceptance gates, not presumed.

## Source and device build gates

`bash godot/tools/build_ios_project.sh --check` remains read-only and needs
no Apple identity. In addition to original exact source/project/preset
invariants, the isolated stage helper checks all 16 runtime Git blob
identities, the 4 original preset bytes digest, no touch feature in any
ordinary preset, exact iPad feature string and native resource filters.
It rejects runtime or project/preset drift before export. On a future
reviewed revised touch source, update these pins explicitly and repeat
source/runtime qualification; do not weaken the gate. Actual project-only
export additionally requires evidence the compiled touch/profile/preference
scripts and existing full native resource paths are in the PCK export log.
Device runtime must separately confirm `OS.has_feature("tc_touch_first")`
and actual active native Metal Forward+.

The existing offered CI file stays **inert** outside .github/workflows.
No actual Mac run before review. Project-only export requires real owner
Apple Team ID (nonsecret 10-character actual identity), actual owner-chosen
bundle identifier and numeric build number, delivered as scoped repository
variables `TC_IOS_TEAM_ID`, `TC_IOS_BUNDLE_ID`, manual input
`build_number`. No fake/sentinel team or bundle allowed, no signing secret
needed for unsigned device structural review. No credentials in logs or repo.
Pinned Mac ARM64 editor/template and Xcode iPhoneOS SDK check, real plugin
device Mach-O qualification. Godot
[Apple embedded exporter](https://github.com/godotengine/godot/blob/6b1d9928daae3867beddb1110a99468b4b09cf34/editor/export/editor_export_platform_apple_embedded.cpp#L2234-L2268)
returns after project-only export; real distribution mode instead makes
archive and exports through Xcode, requiring secure authorized signing and
distribution workflow. The held unsigned Xcode project ZIP is not an IPA,
not installable or App Store ready. Actual iPad private hardware testing
needs real signed development build, separate permission and provisioning.
Do not publish/sign/submit now.

First qualify exact combined source parser and fresh release-profile
native touch/negative/default routes, 12 actual mode journeys, all return/
cancel paths and no duplicate shots, real career saves/explicit OFF; then
actual real iPad touch points/layout/rotation and renderer resource parity.
Full fidelity no artificial graphics reduction. App Store content, signing,
privacy and other submission requirements remain the independent checklist
in IPADOS-NATIVE-FULL-3D-PLAN.md. Current native profile remains held until
the remaining input and device gates pass.
