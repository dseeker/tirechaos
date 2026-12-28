#!/usr/bin/env bash
# INACTIVE QA recipe. Run only on separately approved exact QA and workflow child.
set -euo pipefail
: "${CALDERA_EXACT_APPROVED_QA_PARENT_SHA:?must pin approved QA parent}"
: "${CALDERA_EXACT_APPROVED_WORKFLOW_PATH:?must pin dedicated workflow path}"
: "${RUNNER_TEMP:?ordinary hosted runner required}"
[[ "$CALDERA_EXACT_APPROVED_QA_PARENT_SHA" =~ ^[0-9a-f]{40}$ ]]
[[ "$CALDERA_EXACT_APPROVED_WORKFLOW_PATH" =~ ^\.github/workflows/caldera-thermal-native-[a-z0-9-]+\.yml$ ]]
source=5012f45c02273031ed2edfe7076bc9674135ad14
raw="$RUNNER_TEMP/caldera-thermal-evidence"; mkdir -p "$raw"
trap 'git diff --binary HEAD -- > "$raw/final-tracked.patch"; git status --short --untracked-files=all > "$raw/final-status.txt"' EXIT
check_clean(){ git diff --binary HEAD -- > "$raw/$1-tracked.patch";git status --short --untracked-files=all > "$raw/$1-status.txt";git diff --exit-code HEAD --; }
test "$(git rev-parse HEAD^)" = "$CALDERA_EXACT_APPROVED_QA_PARENT_SHA"
test "$(git rev-parse HEAD~3)" = "$source"
test "$(git diff --name-only HEAD^ HEAD)" = "$CALDERA_EXACT_APPROVED_WORKFLOW_PATH"
test "$(git diff --name-only HEAD~3 HEAD~2)" = 'godot/assets/impact_fx/contact_chips.png.import'
test "$(git hash-object godot/assets/impact_fx/contact_chips.png.import)" = e2fa88fc85c6b9459a0ccd31320f733e9c3d10f3
# QA-only staging contains this script, exact capture, verifier, reference and doc.
printf '%s\n' godot/tests/caldera_thermal_native_matched_views.gd qa/caldera-thermal-route-reference.json qa/verify_caldera_thermal_native_review.py qa/run_caldera_thermal_native_review.inactive.sh godot/docs/CALDERA-THERMAL-INACTIVE-NATIVE-REVIEW.md | sort > "$raw/expected-qa-paths.txt"
git diff --name-only HEAD~2 HEAD^ | sort > "$raw/actual-qa-paths.txt";diff -u "$raw/expected-qa-paths.txt" "$raw/actual-qa-paths.txt"
check_clean pre-setup
for pair in 'godot/scripts/mountain_world.gd 647fda7b37db06b0e26e3676ad487cc955e14ff4' 'godot/shaders/mountain.gdshader 9491697ae2726fe18f6b10c365c9d7b2c0c0b427' 'godot/scripts/caldera_lava_photometric_preview.gd 9b9da64deb245e2627f7ea1afc52b474fd179806' 'godot/shaders/caldera_lava_photometric.gdshaderinc f1a479a3895e8a04103d0e571ba33ed2c31fa193' 'godot/tests/caldera_lava_photometry_source_qa.gd d5195a24bd758a38306f2822a439a7f5b8454c70' 'godot/tests/caldera_lava_art_motion_qa.gd 0cd2d2ce78f745edd94445087eb8d62209a84ba9';do read -r p h <<< "$pair";test "$(git hash-object "$p")" = "$h";done
# Install exact Godot 4.8 by existing verified CI installer and ordinary hosted private display.
export GODOT_CI_BIN="$RUNNER_TEMP/godot-ci/bin" XDG_DATA_HOME="$RUNNER_TEMP/godot-ci/data";export PATH="$GODOT_CI_BIN:$PATH"
{ bash godot/tools/install_godot_ci.sh;sudo apt-get update -q;sudo apt-get install -y xvfb xauth x11-utils mesa-vulkan-drivers vulkan-tools libvulkan1 python3-pil; } > "$raw/setup.log" 2>&1
mkdir -p "$RUNNER_TEMP/caldera-vulkan-xdg";chmod 700 "$RUNNER_TEMP/caldera-vulkan-xdg";export XDG_RUNTIME_DIR="$RUNNER_TEMP/caldera-vulkan-xdg"
mapfile -t icds < <(find /usr/share/vulkan/icd.d -type f -name '*.json' | sort);test "${#icds[@]}" -gt 0
selected="";selected_gpu=""; : > "$raw/vulkan-candidates.tsv"
for icd in "${icds[@]}";do
 log="$raw/vulkan-$(basename "$icd").log"
 if timeout 20 env VK_DRIVER_FILES="$icd" VK_ICD_FILENAMES="$icd" vulkaninfo --summary > "$log" 2>&1;then
 gpu=$(python3 - "$log" <<'PY'
import pathlib,re,sys
s=pathlib.Path(sys.argv[1]).read_text(errors='replace')
for m in re.finditer(r'(?ms)^\s*GPU(\d+):[ \t]*\n(.*?)(?=^\s*GPU\d+:|\Z)',s):
 block=m.group(2)
 if re.search(r'deviceType\s*=\s*PHYSICAL_DEVICE_TYPE_CPU\b',block) and re.search(r'deviceName\s*=.*(?:llvmpipe|lavapipe)',block,re.I):print(m.group(1));break
PY
 );printf '%s\t%s\n' "$icd" "${gpu:-not-cpu-llvmpipe}" >> "$raw/vulkan-candidates.tsv"
 if [[ -z "$selected" && -n "$gpu" ]];then selected="$icd";selected_gpu="$gpu";fi
 else printf '%s\tprobe-failed\n' "$icd" >> "$raw/vulkan-candidates.tsv";fi
done
test -n "$selected";test -n "$selected_gpu";cp "$raw/vulkan-$(basename "$selected").log" "$raw/vulkan-selected-device.log";printf 'ICD=%s\nGPU_INDEX=%s\n' "$selected" "$selected_gpu" > "$raw/vulkan-selected.txt"
export VK_DRIVER_FILES="$selected" VK_ICD_FILENAMES="$selected" LIBGL_ALWAYS_SOFTWARE=1
xvfb-run -a -s '-screen 0 960x540x24 -nolisten tcp' xdpyinfo > "$raw/x11-preflight.txt"
godot --version > "$raw/godot-version.txt";grep -F '4.8.stable.official.6b1d9928d' "$raw/godot-version.txt"
check_clean pre-import
status=0;timeout --signal=TERM --kill-after=10 300 godot --headless --editor --path godot --import --quit > "$raw/import.log" 2>&1 || status=$?;printf '%s\n' "$status" > "$raw/import-exit-status.txt";check_clean post-import;test "$status" = 0
! grep -Ei 'SCRIPT ERROR:|Shader compilation failed|shader error' "$raw/import.log"
base=(--v04-world-preview --caldera-eroded --caldera-lava-art --caldera-lava-art-refined --caldera-lava-ropy --caldera-lava-ropy-radiance)
# Actual source model states independently, including all qualification guards.
for mode in default on negative geometry reservoir missing-base;do
 iso="$RUNNER_TEMP/caldera-source-$mode";mkdir -p "$iso/data" "$iso/config" "$iso/runtime";chmod 700 "$iso/runtime"
 flags=("${base[@]}");case "$mode" in on)flags+=(--review-caldera-thermal-photometry);;negative)flags+=(--review-caldera-thermal-photometry --no-review-caldera-thermal-photometry);;geometry)flags+=(--review-caldera-thermal-photometry --caldera-lava-geometry);;reservoir)flags+=(--review-caldera-thermal-photometry --caldera-lava-reservoir);;missing-base)flags=(--v04-world-preview --caldera-eroded --caldera-lava-art --caldera-lava-art-refined --caldera-lava-ropy --review-caldera-thermal-photometry);;esac
 status=0;timeout --signal=TERM --kill-after=10 90 env XDG_DATA_HOME="$iso/data" XDG_CONFIG_HOME="$iso/config" XDG_RUNTIME_DIR="$iso/runtime" godot --headless --path godot --fixed-fps 120 --script res://tests/caldera_lava_photometry_source_qa.gd -- "${flags[@]}" > "$raw/source-$mode.log" 2>&1 || status=$?;printf '%s\n' "$status" > "$raw/source-$mode-exit-status.txt";check_clean "source-$mode";test "$status" = 0;test -s "$raw/source-$mode.log";! grep -Ei 'SCRIPT ERROR:|shader error' "$raw/source-$mode.log"
done
python3 - "$raw" <<'PY_SOURCE'
import json,pathlib,sys
r=pathlib.Path(sys.argv[1]);modes=['default','on','negative','geometry','reservoir','missing-base'];proof={}
for mode in modes:
 lines=[x for x in (r/f'source-{mode}.log').read_text().splitlines() if x.startswith('CALDERA_THERMAL_PHOTOMETRY_SOURCE ')]
 assert len(lines)==1,mode
 q=json.loads(lines[0].split(' ',1)[1]);assert q['enabled']==(mode=='on') and q['authored_sdf_sample_points']==53854 and q['inside_points']==2236 and q['outside_exact_zero']==51618 and q['positive_emission_samples']==2979 and q['existing_ropy_field_samples_sha256']=='e9e979fc743cda67a744dc52a34a60efcf3668e38b62f2cc057f6ba08d4c5973',mode
 proof[mode]=q
(r/'actual-six-source-proof.json').write_text(json.dumps(proof,indent=2)+'\n')
PY_SOURCE
# Two sequential real actual native arms, one attempt each, no retries.
for arm in baseline positive;do
 out="$raw/$arm";iso="$RUNNER_TEMP/caldera-native-$arm";mkdir -p "$out" "$iso/data" "$iso/config" "$iso/runtime";chmod 700 "$iso/runtime"
 flags=("${base[@]}" --thermal-arm="$arm" --thermal-capture-dir="$out");if [[ "$arm" = positive ]];then flags+=(--review-caldera-thermal-photometry);else flags+=(--no-review-caldera-thermal-photometry);fi
 status=0;timeout --signal=TERM --kill-after=10 300 xvfb-run -a -s '-screen 0 960x540x24 -nolisten tcp' env XDG_DATA_HOME="$iso/data" XDG_CONFIG_HOME="$iso/config" XDG_RUNTIME_DIR="$iso/runtime" godot --path godot --rendering-method forward_plus --rendering-driver vulkan --gpu-index "$selected_gpu" --display-driver x11 --audio-driver Dummy --resolution 960x540 --fixed-fps 120 --script res://tests/caldera_thermal_native_matched_views.gd -- "${flags[@]}" > "$out/godot.log" 2>&1 || status=$?;printf '%s\n' "$status" > "$out/exit-status.txt";check_clean "native-$arm";test "$status" = 0;grep -Ei 'Vulkan.*(llvmpipe|lavapipe)' "$out/godot.log";test -s "$out/report.json";test "$(find "$out" -maxdepth 1 -name '*.png' | wc -l)" = 3
done
python3 qa/verify_caldera_thermal_native_review.py "$raw" qa/caldera-thermal-route-reference.json > "$raw/actual-verification.log" 2>&1
check_clean after-verifier
