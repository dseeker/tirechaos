#!/usr/bin/env bash
# Held, manually invoked unsigned iPad device project/compile review.
# Requires a real Apple Team ID/bundle ID but no certificates or provisioning.
# Does not archive for distribution, submit, sign an app, install or publish.
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd -P)"
source_sha="$(git -C "$root" rev-parse HEAD)"
[[ "$source_sha" =~ ^[0-9a-f]{40}$ ]]
if [[ "${1:-}" == "--check" ]]; then
  [[ $# == 1 ]]; exec python3 "$root/godot/tools/prepare_ios_stage.py" --project "$root/godot" --source "$source_sha"
fi
[[ $# == 1 && "$1" == /* ]] || { echo "usage: $0 --check | /absolute/new-output-directory"; exit 2; }
# Check explicit owner-supplied identity before consuming runner minutes/disk.
: "${TC_IOS_TEAM_ID:?actual nonsecret Apple Team ID required}"
: "${TC_IOS_BUNDLE_ID:?actual owner-chosen bundle identifier required}"
: "${TC_IOS_BUILD_NUMBER:?actual numeric build number required}"
[[ "$TC_IOS_TEAM_ID" =~ ^[A-Z0-9]{10}$ ]]
[[ "$TC_IOS_BUNDLE_ID" =~ ^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+){2,}$ && "$TC_IOS_BUNDLE_ID" != com.example.* && "$TC_IOS_BUNDLE_ID" != org.example.* ]]
[[ "$TC_IOS_BUILD_NUMBER" =~ ^[1-9][0-9]{0,3}(\.[0-9]{1,2}){0,2}$ ]]
[[ "$(uname -s)" == Darwin && "$(uname -m)" == arm64 ]] || { echo "real macOS arm64 with Xcode is required for iOS export"; exit 2; }
[[ -z "$(git -C "$root" status --porcelain --untracked-files=no)" ]] || { echo "tracked checkout dirty; refuse export"; exit 2; }
command -v xcodebuild >/dev/null
command -v xcrun >/dev/null
sdk="$(xcrun --sdk iphoneos --show-sdk-version)"
major="${sdk%%.*}"
[[ "$major" =~ ^[0-9]+$ && "$major" -ge 26 ]]
[[ "$(godot --version)" == "4.8.stable.official.6b1d9928d" ]]
output="$1"
mkdir -p "$output"
output="$(cd "$output" && pwd -P)"
[[ "$output" != "$root" && "$output" != "$root/"* ]] || { echo "output must be outside repository"; exit 2; }
[[ -z "$(ls -A "$output")" ]] || { echo "output not empty; no overwrite"; exit 2; }
work="$(mktemp -d "$output/.ios-build.XXXXXX")"
trap 'rm -rf "$work"' EXIT
xcodebuild -version | tee "$output/xcode-version.txt"
xcrun --sdk iphoneos --show-sdk-path >> "$output/xcode-version.txt"
printf '%s\n' "$sdk" >> "$output/xcode-version.txt"
mkdir -p "$work/project" "$work/export"
git -C "$root" archive "$source_sha" godot | tar -xf - -C "$work/project"
project="$work/project/godot"
printf '%s\n' "$source_sha" > "$project/.tire-chaos-ios-stage"
python3 "$project/tools/prepare_ios_stage.py" --project "$project" --source "$source_sha" \
  --apply --team "$TC_IOS_TEAM_ID" --bundle "$TC_IOS_BUNDLE_ID" --build "$TC_IOS_BUILD_NUMBER" | tee "$output/stage-policy.json"
numeric="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$output/stage-policy.json")"
python3 "$project/tools/install_voxel_tools.py" --project "$project" 2>&1 | tee "$output/voxel-install.log"
python3 "$project/tools/install_terrain3d_pinned.py" 2>&1 | tee "$output/terrain3d-install.log"
voxel="$project/addons/zylann.voxel/bin/libvoxel.ios.template_release.arm64.dylib"
terrain="$project/addons/terrain_3d/bin/libterrain.ios.release.universal.dylib"
test -s "$voxel" && test -s "$terrain"
# Metadata in upstream configs is not actual binary/platform proof.
python3 "$project/tools/verify_ios_device_build.py" --voxel "$voxel" --terrain "$terrain" | tee "$output/native-library-slices.json"
godot --headless --path "$project" --editor --import --quit 2>&1 | tee "$output/import.log"
if grep -E 'SCRIPT ERROR:|Parse Error:|Failed loading resource|Error loading extension' "$output/import.log"; then
  echo "import/runtime plugin error; no qualification"; exit 1
fi
# Project-only Godot export requires .ipa path extension to choose the
# generated project name, but it does not produce a distributable IPA.
name=TireChaos_iPad
godot --headless --path "$project" --export-release "iPadOS Full 3D (unsigned review)" "$work/export/$name.ipa" 2>&1 | tee "$output/export.log"
test -s "$work/export/$name.xcodeproj/project.pbxproj"
test ! -e "$work/export/$name.ipa"
if grep -E 'SCRIPT ERROR:|Parse Error:|ERROR: Export|Code signing failed|Failed loading resource' "$output/export.log"; then
  echo "Godot export error; no qualification"; exit 1
fi
# Verify actual recorded packed native paths, not just include-filter strings.
for entry in \
  'res://assets/elevation/swiss/detail/detail_07_06.bin' \
  'res://assets/elevation/kilauea_survey/summit_float32.bin' \
  'res://assets/elevation/dolomite_survey/schlern_lossless.bin' \
  'res://assets/elevation/highland_survey/glencoe_lossless.bin' \
  'res://assets/career_tires/reference_profiles.json' \
  'res://assets/voxel/basalt_state_0.res' \
  'res://scripts/touch_first_controls.gdc' \
  'res://scripts/touch_copy_review.gdc' \
  'res://scripts/experimental_features.gdc' \
  'res://scripts/advanced_trials.gdc' \
  'res://scripts/tire_trials.gdc' \
  'res://scripts/avalanche.gdc' \
  'res://scripts/chaos_creator.gdc' \
  'res://scripts/tire_lab.gdc' \
  'res://scripts/golf_timing_hud.gdc' \
  'res://scripts/everest/everest_launch_panel.gdc' \
  'res://scripts/everest/everest_compact_touch_launch_panel.gdc' \
  'res://scripts/everest/everest_nextgen_stage.gdc' \
  'res://scripts/swiss/swiss_career_touch_launch_panel.gdc' \
  'res://scripts/swiss/swiss_nextgen_stage.gdc' \
  'res://scripts/touch_first_profile.gdc' \
  'res://scripts/touch_preference_provenance.gdc' \
  'res://scripts/player_settings.gdc' \
  'res://scripts/free_explore_map.gdc' \
  'res://scripts/free_explore_panel.gdc' \
  'res://scripts/native_touch_safe_area_policy.gdc' \
  'res://scripts/native_touch_safe_area_owner_review.gdc' \
  'res://scripts/mode_navigation.gdc' \
  'res://scripts/mode_hub.gdc' \
  'res://scripts/career_garage.gdc' \
  'res://scripts/descent.gdc' \
  'res://project.binary'; do
  grep -F "Storing File: $entry" "$output/export.log" >/dev/null
done
if grep -E 'Storing File: res://scripts/(web_touch_cancel_bridge|ipad_web_portrait_viewport_review|legacy_tablet_settings_layout)\.' "$output/export.log"; then
  echo "unexpected Web-only helper in native project export"; exit 1
fi
# This is a generic ARM64 DEVICE compile, not Simulator or a signed archive.
xcodebuild -list -json -project "$work/export/$name.xcodeproj" > "$output/xcode-project-list.json"
xcodebuild -project "$work/export/$name.xcodeproj" -scheme "$name" \
  -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' \
  -derivedDataPath "$work/derived" \
  ARCHS=arm64 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  build 2>&1 | tee "$output/xcode-unsigned-device-build.log"
test -d "$work/derived/Build/Products/Release-iphoneos"
find "$work/derived/Build/Products/Release-iphoneos" -maxdepth 1 -name '*.app' -type d -print > "$work/apps.txt"
[[ "$(wc -l < "$work/apps.txt" | tr -d ' ')" == 1 ]]
app="$(cat "$work/apps.txt")"
python3 "$project/tools/verify_ios_device_build.py" --app "$app" --bundle "$TC_IOS_BUNDLE_ID" \
  --version "$numeric" --build "$TC_IOS_BUILD_NUMBER" --source "$source_sha" | tee "$output/unsigned-device-verification.json"
# Retain a reusable exported Xcode project and all game data/third-party notices
# (not an unsigned .app presented as a downloadable IPA).
package="$work/export/REVIEW-NOTICES"
mkdir -p "$package"
cp "$project/LICENSE" "$project/assets/ASSET-SOURCES.md" "$project/GPU-PLAYTEST.md" "$package/"
cp "$project/assets/voxel/VOXEL-TOOLS-LICENSE.md" "$package/"
cp "$project/vendor/terrain3d/LICENSE.txt" "$package/Terrain3D-LICENSE.txt"
cp "$project/assets/fonts/OFL.txt" "$package/FONT-OFL.txt"
cp "$project/assets/fonts/OFL-UI-SYMBOLS.txt" "$package/FONT-UI-SYMBOLS-OFL.txt"
cp "$project/assets/elevation/NOTICES.txt" "$package/ELEVATION-NOTICES.txt"
cp "$project/assets/elevation/everest/NOTICES.txt" "$package/EVEREST-ELEVATION-NOTICES.txt"
cp "$project/assets/audio/field/SOURCES.md" "$package/AUDIO-SOURCES.md"
printf 'Source: %s\nVersion: %s\nBuild: %s\nUNSIGNED Xcode project + compiled iPhoneOS device structure only. No IPA, App Store validation, device execution, actual Metal render or touch parity.\n' \
  "$source_sha" "$numeric" "$TC_IOS_BUILD_NUMBER" > "$package/BUILD-INFO.txt"
(cd "$work/export"; zip -q -r -y "$output/TireChaos-iPadOS-Xcode-UNSIGNED-REVIEW.zip" .)
(cd "$output"; shasum -a 256 TireChaos-iPadOS-Xcode-UNSIGNED-REVIEW.zip > SHA256SUMS-iPadOS-review.txt)
[[ -z "$(git -C "$root" status --porcelain --untracked-files=no)" ]] || { echo "source checkout changed unexpectedly"; exit 1; }
echo "UNSIGNED iPhoneOS arm64 structural review complete. No signing, app install, or distribution."
