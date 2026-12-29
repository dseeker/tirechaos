# Native iPadOS — full 3D review plan (held)

Status: source-only; based on the verified public v0.4.6-preview
`440c9b90f74aeed8bd1e540b7c3cb5632999c4ed`. No Mac/iPad build,
signed IPA, store upload, hardware rendering or touch acceptance is claimed.
This branch does not change ordinary desktop/Web profiles or the existing game.

## Fidelity target

Use ARM64 **native Metal Forward+**, not the browser or a lower renderer.
Godot defaults mobile platforms to Mobile; the isolated exported project
therefore explicitly sets `renderer/rendering_method.mobile="forward_plus"`,
`rendering_device/driver.ios="metal"`, and disables compatibility fallback
for qualification. Do not silently downgrade if it fails. iPadOS 16 is the
minimum deployment target (distinct from the required current Xcode SDK).
Enable ETC2/ASTC import for iOS while retaining the same selected source assets,
survey terrain, tire geometry and textures, plugins, physical light units,
TAA/MSAA capability, Jolt Physics at 120 Hz, modes and saved visual settings.
A later explicit alternative renderer/quality preset may be offered, not
selected in place of full 3D. M1 hardware eligibility is not a measured FPS,
memory budget, thermal or visual guarantee.

References: [Godot native iOS export](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_ios.html),
[hardware requirements](https://docs.godotengine.org/en/4.8/about/system_requirements.html),
[renderers](https://docs.godotengine.org/en/4.8/tutorials/rendering/renderers.html),
[project settings](https://docs.godotengine.org/en/4.8/classes/class_projectsettings.html).
The iOS simulator is not the full Forward+ device qualification route.
A real iPad is mandatory before claiming native fidelity. Current platform
settings, and all old export preset bytes, stay intact.

## Held implementation and reproducible gates

* Append an iPad-only, non-runnable, project-only export preset using exactly
  the native desktop asset filters. No team, bundle ID, build number,
  provisioning profile or signing credentials committed.
* `bash godot/tools/build_ios_project.sh --check` is read-only, needs no
  Apple identity or Mac, and checks original project invariants, old profile
  parity, blank identity fields and intended user-visible renderer changes.
* An actual device compile needs a real Mac ARM64 runner with Xcode and the
  iPhoneOS SDK. The offered CI YAML is deliberately documentation-only, outside
  .github/workflows. It does not activate or alter the release workflow.
* Actual `TC_IOS_TEAM_ID` (nonsecret Apple team identity),
  `TC_IOS_BUNDLE_ID` (owner-chosen unique ID), and numeric, monotonically
  increasing `TC_IOS_BUILD_NUMBER` are required for export. No fake IDs.
  Godot's project export validates the team identity even with project-only
  export; source [Apple embedded exporter](https://github.com/godotengine/godot/blob/6b1d9928daae3867beddb1110a99468b4b09cf34/editor/export/editor_export_platform_apple_embedded.cpp),
  [iOS device family mapping](https://github.com/godotengine/godot/blob/6b1d9928daae3867beddb1110a99468b4b09cf34/platform/ios/export/export_plugin.cpp).
* Pinned official engine 4.8 stable 6b1d9928d, macOS editor 66,346,009
  bytes SHA256 dfeed8673bc0795672fd895cec7ec0b0a7fe11185b1bff75cfe9883af6f1868a;
  official export templates 1,351,038,273 bytes SHA256
  b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78.
  Published metadata verified; bytes must still be verified on runner.
* Real tracked Git archive staged outside source checkout; only the isolated
  project/settings overrides and identity fields are written. No dependence
  on a mutable working tree. Source project version maps to numeric 0.4.6
  plus separately configured Apple build number.
* Reuse pinned Voxel Tools v1.7x and Terrain3D v1.1.0-stable installers.
  Upstream source descriptors declare the ARM64 iOS release dylib
  `libvoxel.ios.template_release.arm64.dylib` and universal
  `libterrain.ios.release.universal.dylib`. Published package digest metadata:
  Voxel Tools 54,457,774 bytes SHA256
  600737572a5e25541ba6f503e842a3717ba19afafa5474510a6ceff995a1d2d8,
  Terrain3D 45,665,295 bytes SHA256
  51b78bc758f5759cbc8eaaab14e5cf4e8661717e265fdd760f5abf945f15b243.
  Metadata is not native plugin evidence; inspect actual binary Mach-O
  platform and architecture, reject missing/simulator-only slices. Terrain3D
  iOS is experimental, so actual extension loading/runtime and visual
  qualification remain mandatory. No silently omitted plugin.
  [Voxel release](https://github.com/Zylann/godot_voxel/releases/tag/v1.7x),
  [Terrain release](https://github.com/TokisanGames/Terrain3D/releases/tag/v1.1.0-stable),
  [Terrain platforms](https://terrain3d.readthedocs.io/en/1.1/docs/platforms.html).
* Parser/import clean, export log must name representative Swiss, Caldera,
  Dolomite, Highland, tire reference and voxel assets. Build generated
  Xcode project with generic iPhoneOS device destination, ARCHS=arm64,
  CODE_SIGNING_ALLOWED=NO; verify actual executable/platform and both native
  frameworks, packaged GDPC, iPad family, minimum OS, game/build identities,
  privacy manifest. Preserve raw errors; fail closed. Ad-hoc signing of
  extension binaries by the exporter is only structural preparation, not
  signing an installable app.
* Ship no distributable IPA at this gate. On success only, package reusable
  **unsigned Xcode project** ZIP with sources/licenses and SHA256 receipt.
  Logs mark actual build/verification separately from full device playtesting.
  Do not attach this ZIP to existing public releases automatically.

## Real iPad release acceptance

Existing mouse/touch emulation is insufficient. Coordinate with touch-UX
workstream: accessible native launch power, aim ±70°/360°, charge/release
without duplicate launch, camera cycle, HUD, pause/resume, back and menus,
Garage Detail/tire fitting, all twelve modes and six stages, all 15 tires,
developer unlocked testing. No required keyboard. Check safe areas, both
landscape rotations, resizing, background/interruption with held gesture
cancel, focus/accessibility. State ownership must not create accidental shots.
Check ordinary desktop controller/keyboard and Web routes unchanged.

Physical M1 iPad: record actual active renderer Metal+Forward+, ClassDB
extension availability, active Jolt and actual full content/visual settings.
Run impacts, terrain transitions, particles, vegetation, water, snow, lens
effects, true scale and saved OFF toggles; capture actual frames/traces and
return navigation. Inspect sustained thermal/memory and device stability
without imposing lower visual fidelity. Do not conflate Xcode device compile
with real hardware launch. Apple supports optional increased memory entitlement
only on eligible devices; not enabled by default:
[entitlement](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.kernel.increased-memory-limit).
Avoid deprecated full-screen lock; qualification needs actual iPad layout
resizing: [Apple migration](https://developer.apple.com/documentation/technotes/tn3192-Migrating-your-app-from-the-deprecated-UIRequiresFullScreen-key).

Keep save schema and filename `user://descent_career_v2.cfg` (+ .previous),
`descent_scores.cfg`, `tirechaos-settings.cfg`. New iOS app sandbox is not
automatically the desktop or browser data store; add explicit user-authorized
save export/import only as separate future work. Never clear browser origin.

## Signing and App Store are distinct gates

1. Read-only static source check: no Apple account.
2. Unsigned Xcode project and arm64 device build: actual nonsecret team and
   bundle ID plus real Mac SDK. Not installable or App Store ready.
3. Development/ad-hoc package: registered target where applicable,
   real certificate/private key and provisioning. Owner authorization and
   secure secret storage; never place secrets in source/artifacts.
4. App Store distribution signed IPA and TestFlight/App Store Connect upload:
   Apple Developer Program account and app record, approved signing/profile,
   valid bundle ID/build beyond existing upload, current SDK, submission
   metadata and explicit separate approval. No upload/submission in held plan.

Current December 2026 Apple requirement is Xcode 26/iPadOS 26 SDK or newer;
Apple has announced Xcode 27 SDK from April 2027, so re-check before upload:
[SDK requirements](https://developer.apple.com/support/upcoming-requirements/requirement-20260428a/),
[submission](https://developer.apple.com/app-store/submitting/).
[Development profile](https://developer.apple.com/help/account/provisioning-profiles/create-a-development-provisioning-profile/),
[Ad-hoc profile](https://developer.apple.com/help/account/provisioning-profiles/create-an-ad-hoc-provisioning-profile/),
[Store profile](https://developer.apple.com/help/account/provisioning-profiles/create-an-app-store-provisioning-profile/),
[upload](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/).

Provide real iPad screenshots, opaque 1024px app icon, launch presentation,
support/privacy URLs and in-app policy, accurate privacy/data declarations,
age rating and content rights/licenses, export compliance and relevant
regional trader metadata. **Potential App Review rejection risk:** the game
contains dramatic realistic animal fatal impacts. Apple's objectionable
content guideline 1.1.2 explicitly restricts realistic killing/abuse depictions
of people or animals. That requires an honest content review and owner
decision before submission; do not silently change existing desktop/Web,
hide features from reviewers, or imply an age rating guarantees acceptance.
[App Review](https://developer.apple.com/app-store/review/guidelines/),
[privacy](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/),
[age rating](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating).

Runner proposal: macos-26 ARM64, no signing, no secrets, read-only repository,
manual invocation only. Runner capacity is not iPad hardware:
[GitHub hosted runners](https://docs.github.com/en/actions/how-tos/write-workflows/choose-where-workflows-run/choose-the-runner-for-a-job).
