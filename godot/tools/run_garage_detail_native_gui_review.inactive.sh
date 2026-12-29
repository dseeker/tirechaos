#!/usr/bin/env bash
# Inactive source-only recipe. Do NOT invoke as a local shortcut; requires the
# separately approved isolated workflow-only child and exact immutable pins.
set -euo pipefail
: "${GARAGE_NATIVE_QA_SOURCE:?pin reviewed QA source commit}"
: "${GARAGE_NATIVE_QA_TREE:?pin reviewed QA source tree}"
: "${GARAGE_NATIVE_QA_BRANCH:?pin unique review branch refs/heads/...}"
: "${GARAGE_NATIVE_QA_WORKFLOW_PATH:?pin exact workflow child path}"
: "${RUNNER_TEMP:?hosted runner only}"
[[ "$GARAGE_NATIVE_QA_SOURCE" =~ ^[0-9a-f]{40}$ && "$GARAGE_NATIVE_QA_TREE" =~ ^[0-9a-f]{40}$ ]]
[[ "$GARAGE_NATIVE_QA_WORKFLOW_PATH" =~ ^\.github/workflows/held-garage-detail-native-gui-[a-z0-9-]+\.yml$ ]]
[[ "${GITHUB_RUN_ATTEMPT:-}" = 1 && "${GITHUB_EVENT_NAME:-}" = push && "${GITHUB_REF:-}" = "$GARAGE_NATIVE_QA_BRANCH" ]]
raw="$RUNNER_TEMP/garage-detail-native-gui-raw";mkdir -p "$raw"
finalize(){ rc=$?;set +e;git diff --binary HEAD -- > "$raw/final-tracked.patch";git diff --binary --cached HEAD -- > "$raw/final-staged.patch";git status --short --untracked-files=all > "$raw/final-status.txt";printf '%s\n' "$rc" > "$raw/final-exit.txt"; }
trap finalize EXIT
snap(){ git diff --binary HEAD -- > "$raw/$1-tracked.patch";git diff --binary --cached HEAD -- > "$raw/$1-staged.patch";git status --short --untracked-files=all > "$raw/$1-status.txt";git diff --exit-code HEAD --;git diff --cached --exit-code HEAD --; }
test "$(git rev-parse HEAD^)" = "$GARAGE_NATIVE_QA_SOURCE"
test "$(git rev-parse "$GARAGE_NATIVE_QA_SOURCE^{tree}")" = "$GARAGE_NATIVE_QA_TREE"
test "$(git diff --name-only HEAD^ HEAD)" = "$GARAGE_NATIVE_QA_WORKFLOW_PATH"
[[ "$(git hash-object godot/assets/impact_fx/contact_chips.png.import)" = e2fa88fc85c6b9459a0ccd31320f733e9c3d10f3 ]]
snap pre-setup
export GODOT_CI_BIN="$RUNNER_TEMP/godot-ci/bin" XDG_DATA_HOME="$RUNNER_TEMP/godot-ci/data";export PATH="$GODOT_CI_BIN:$PATH"
{ bash godot/tools/install_godot_ci.sh;sudo apt-get update -q;sudo apt-get install -y xvfb xauth x11-utils mesa-vulkan-drivers vulkan-tools libvulkan1 python3-pil; } > "$raw/setup.log" 2>&1
mkdir -p "$RUNNER_TEMP/garage-vulkan-xdg";chmod 700 "$RUNNER_TEMP/garage-vulkan-xdg";export XDG_RUNTIME_DIR="$RUNNER_TEMP/garage-vulkan-xdg"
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
snap pre-import
status=0;timeout --signal=TERM --kill-after=10 300 godot --headless --editor --path godot --import --quit > "$raw/import.log" 2>&1 || status=$?;printf '%s\n' "$status" > "$raw/import-exit-status.txt";snap post-import;test "$status" = 0
! grep -Ei 'SCRIPT ERROR:|Shader compilation failed|shader error' "$raw/import.log"
# Reconstructed exact immutable fixture must parse again after actual import.
snap pre-parser
status=0;timeout --signal=TERM --kill-after=10 60 godot --headless --path godot --check-only --script res://tests/garage_detail_native_gui_review.gd > "$raw/parser.log" 2>&1 || status=$?;printf '%s\n' "$status" > "$raw/parser-exit-status.txt";snap post-parser;test "$status" = 0
! grep -Ei 'SCRIPT ERROR:|Parse Error|Shader compilation failed|shader error' "$raw/parser.log"
# First separately reviewed arm only: central ownership + explicit Detail.
# Full 960x540 native UI, actual studio viewport, no gameplay injection.
iso="$RUNNER_TEMP/garage-native-central";out="$raw/central";mkdir -p "$out" "$iso/data" "$iso/config" "$iso/runtime";chmod 700 "$iso/runtime"
snap pre-capture
status=0;timeout --signal=TERM --kill-after=10 300 xvfb-run -a -s '-screen 0 960x540x24 -nolisten tcp' env XDG_DATA_HOME="$iso/data" XDG_CONFIG_HOME="$iso/config" XDG_RUNTIME_DIR="$iso/runtime" godot --path godot --rendering-method forward_plus --rendering-driver vulkan --gpu-index "$selected_gpu" --display-driver x11 --audio-driver Dummy --resolution 960x540 --fixed-fps 120 --script res://tests/garage_detail_native_gui_review.gd -- --controller-menu-review --review-arm=central --capture-dir="$out" > "$out/godot.log" 2>&1 || status=$?;printf '%s\n' "$status" > "$out/exit-status.txt";snap post-capture;test "$status" = 0
! grep -Ei 'SCRIPT ERROR:|Shader compilation failed|shader error' "$out/godot.log"
test "$(find "$out" -maxdepth 1 -type f -name '*.png' | wc -l)" -eq 14
python3 - "$raw/vulkan-selected-device.log" "$selected_gpu" "$out/report.json" "$out/godot.log" <<'PY'
import json,pathlib,re,sys
s=pathlib.Path(sys.argv[1]).read_text(errors='replace');index=int(sys.argv[2]);r=json.loads(pathlib.Path(sys.argv[3]).read_text());g=pathlib.Path(sys.argv[4]).read_text(errors='replace')
rows=[m.group(2) for m in re.finditer(r'(?ms)^\s*GPU(\d+):[ \t]*\n(.*?)(?=^\s*GPU\d+:|\Z)',s) if int(m.group(1))==index];assert len(rows)==1
b=rows[0];assert re.search(r'deviceType\s*=\s*PHYSICAL_DEVICE_TYPE_CPU\b',b);name=re.search(r'deviceName\s*=\s*(.+)',b).group(1).strip();assert re.search(r'llvmpipe|lavapipe',name,re.I)
actual=r['adapter'].strip();assert actual and (actual==name or actual in name or name in actual);assert any(actual.lower() in l.lower() and 'vulkan' in l.lower() and re.search(r'device #'+str(index)+r'\b',l,re.I) for l in g.splitlines());print('actual selected CPU Vulkan index/device:',index,name,'Godot adapter',actual)
PY
python3 godot/tools/verify_garage_detail_native_gui_review.py "$out" --arm central > "$raw/independent-gui-verification.log" 2>&1
snap after-verifier
