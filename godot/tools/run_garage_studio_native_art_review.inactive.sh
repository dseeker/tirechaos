#!/usr/bin/env bash
# Inactive source-only recipe. Do NOT invoke as a local shortcut; requires the
# separately approved isolated workflow-only child and exact immutable pins.
set -euo pipefail
: "${GARAGE_STUDIO_ART_QA_SOURCE:?pin reviewed QA source commit}"
: "${GARAGE_STUDIO_ART_QA_TREE:?pin reviewed QA source tree}"
: "${GARAGE_STUDIO_ART_QA_BRANCH:?pin unique review branch refs/heads/...}"
: "${GARAGE_STUDIO_ART_QA_WORKFLOW_PATH:?pin exact workflow child path}"
: "${RUNNER_TEMP:?hosted runner only}"
[[ "$GARAGE_STUDIO_ART_QA_SOURCE" =~ ^[0-9a-f]{40}$ && "$GARAGE_STUDIO_ART_QA_TREE" =~ ^[0-9a-f]{40}$ ]]
[[ "$GARAGE_STUDIO_ART_QA_WORKFLOW_PATH" =~ ^\.github/workflows/held-garage-studio-art-native-[a-z0-9-]+\.yml$ ]]
[[ "${GITHUB_RUN_ATTEMPT:-}" = 1 && "${GITHUB_EVENT_NAME:-}" = push && "${GITHUB_REF:-}" = "$GARAGE_STUDIO_ART_QA_BRANCH" ]]
raw="$RUNNER_TEMP/garage-studio-art-native-raw";mkdir -p "$raw"
finalize(){ local rc=$? guard=0;set +e;git diff --binary HEAD -- > "$raw/final-tracked.patch" || guard=1;git diff --binary --cached HEAD -- > "$raw/final-staged.patch" || guard=1;git status --short --untracked-files=all > "$raw/final-status.txt" || guard=1;test ! -s "$raw/final-tracked.patch" && test ! -s "$raw/final-staged.patch" || guard=1;printf '%s\n' "$guard" > "$raw/final-source-guard.txt";if [[ "$rc" = 0 && "$guard" != 0 ]];then rc=1;fi;printf '%s\n' "$rc" > "$raw/final-exit.txt";trap - EXIT;exit "$rc"; }
trap finalize EXIT
snap(){ git diff --binary HEAD -- > "$raw/$1-tracked.patch";git diff --binary --cached HEAD -- > "$raw/$1-staged.patch";git status --short --untracked-files=all > "$raw/$1-status.txt";git diff --exit-code HEAD --;git diff --cached --exit-code HEAD --; }
test "$(git rev-parse HEAD^)" = "$GARAGE_STUDIO_ART_QA_SOURCE"
test "$(git rev-parse "$GARAGE_STUDIO_ART_QA_SOURCE^{tree}")" = "$GARAGE_STUDIO_ART_QA_TREE"
test "$(git diff --name-only HEAD^ HEAD)" = "$GARAGE_STUDIO_ART_QA_WORKFLOW_PATH"
[[ "$(git hash-object godot/assets/impact_fx/contact_chips.png.import)" = e2fa88fc85c6b9459a0ccd31320f733e9c3d10f3 ]]
snap pre-setup
export GODOT_CI_BIN="$RUNNER_TEMP/godot-ci/bin" XDG_DATA_HOME="$RUNNER_TEMP/godot-ci/data";export PATH="$GODOT_CI_BIN:$PATH"
{ bash godot/tools/install_godot_ci.sh;sudo apt-get update -q;sudo apt-get install -y xvfb xauth x11-utils mesa-vulkan-drivers vulkan-tools libvulkan1 python3-pil python3-numpy; } > "$raw/setup.log" 2>&1
mkdir -p "$RUNNER_TEMP/garage-art-vulkan-xdg";chmod 700 "$RUNNER_TEMP/garage-art-vulkan-xdg";export XDG_RUNTIME_DIR="$RUNNER_TEMP/garage-art-vulkan-xdg"
mapfile -t icds < <(find /usr/share/vulkan/icd.d -type f -name '*.json' | sort);test "${#icds[@]}" -gt 0
selected="";selected_gpu="";qualifying=0; : > "$raw/vulkan-candidates.tsv"
for icd in "${icds[@]}";do
 log="$raw/vulkan-$(basename "$icd").log"
 if timeout 20 env VK_DRIVER_FILES="$icd" VK_ICD_FILENAMES="$icd" vulkaninfo --summary > "$log" 2>&1;then
 gpu=$(python3 - "$log" <<'PY'
import pathlib,re,sys
s=pathlib.Path(sys.argv[1]).read_text(errors='replace')
for m in re.finditer(r'(?ms)^\s*GPU(\d+):[ \t]*\n(.*?)(?=^\s*GPU\d+:|\Z)',s):
 block=m.group(2)
 if re.search(r'deviceType\s*=\s*PHYSICAL_DEVICE_TYPE_CPU\b',block) and re.search(r'deviceName\s*=.*(?:llvmpipe|lavapipe)',block,re.I):print(m.group(1))
PY
 );printf '%s\t%s\n' "$icd" "${gpu:-not-cpu-llvmpipe}" >> "$raw/vulkan-candidates.tsv"
 if [[ -n "$gpu" ]];then [[ "$gpu" =~ ^[0-9]+$ ]];qualifying=$((qualifying+1));selected="$icd";selected_gpu="$gpu";fi
 else printf '%s\tprobe-failed\n' "$icd" >> "$raw/vulkan-candidates.tsv";fi
done
test "$qualifying" = 1;test -n "$selected";test -n "$selected_gpu";cp "$raw/vulkan-$(basename "$selected").log" "$raw/vulkan-selected-device.log";printf 'ICD=%s\nGPU_INDEX=%s\n' "$selected" "$selected_gpu" > "$raw/vulkan-selected.txt"
export VK_DRIVER_FILES="$selected" VK_ICD_FILENAMES="$selected" LIBGL_ALWAYS_SOFTWARE=1
xvfb-run -a -s '-screen 0 960x540x24 -nolisten tcp' xdpyinfo > "$raw/x11-preflight.txt"
godot --version > "$raw/godot-version.txt";grep -F '4.8.stable.official.6b1d9928d' "$raw/godot-version.txt"
exe="$(realpath "$(command -v godot)")";sha256sum "$exe" > "$raw/godot-executable.sha256"
test "$(cut -d' ' -f1 "$raw/godot-executable.sha256")" = 282e94c68452b889e85f8ce42bc08ddc3bab8fce0633c567ddd4856c02e1942a
snap pre-import
status=0;timeout --signal=TERM --kill-after=10 300 godot --headless --editor --path godot --import --quit > "$raw/import.log" 2>&1 || status=$?;printf '%s\n' "$status" > "$raw/import-exit-status.txt";snap post-import;test "$status" = 0
if grep -Ei 'SCRIPT ERROR:|Shader compilation failed|shader error' "$raw/import.log";then exit 1;fi
# Reconstructed exact immutable fixture must parse again after actual import.
snap pre-parser
status=0;timeout --signal=TERM --kill-after=10 60 godot --headless --path godot --check-only --script res://tests/garage_studio_native_art_review.gd > "$raw/parser.log" 2>&1 || status=$?;printf '%s\n' "$status" > "$raw/parser-exit-status.txt";snap post-parser;test "$status" = 0
if grep -Ei 'SCRIPT ERROR:|Parse Error|Shader compilation failed|shader error' "$raw/parser.log";then exit 1;fi
# Four matched genuine native Forward+ captures, one bounded process per arm.
# The same exact selected CPU device, true-scale view, actual UI and settings
# semantics in each. Explicit artist's fixed-yaw diagnostic, not gameplay video.
run_arm(){
 local arm=$1;shift;local iso="$RUNNER_TEMP/garage-art-$arm" out="$raw/$arm" rc=0
 mkdir -p "$out" "$iso/data" "$iso/config" "$iso/runtime";chmod 700 "$iso/runtime"
 snap "$arm-pre-capture"
 printf '%s\n' "$arm" "$@" > "$out/arguments.txt"
 timeout --signal=TERM --kill-after=10 300 xvfb-run -a -s '-screen 0 960x540x24 -nolisten tcp' env XDG_DATA_HOME="$iso/data" XDG_CONFIG_HOME="$iso/config" XDG_RUNTIME_DIR="$iso/runtime" godot --path godot --rendering-method forward_plus --rendering-driver vulkan --gpu-index "$selected_gpu" --display-driver x11 --audio-driver Dummy --resolution 960x540 --fixed-fps 120 --script res://tests/garage_studio_native_art_review.gd -- --controller-menu-review --art-arm="$arm" --capture-dir="$out" "$@" > "$out/godot.log" 2>&1 || rc=$?
 printf '%s\n' "$rc" > "$out/exit-status.txt";snap "$arm-post-capture"
}
run_arm stock
run_arm light --garage-studio-cyclorama-review
run_arm rubber --garage-studio-rubber-source-review
run_arm both --garage-studio-cyclorama-review --garage-studio-rubber-source-review
# Independent actual renderer identity check for all four isolated reports.
python3 - "$raw/vulkan-selected-device.log" "$selected_gpu" "$raw" <<'PY'
import json,pathlib,re,sys
s=pathlib.Path(sys.argv[1]).read_text(errors='replace');index=int(sys.argv[2]);raw=pathlib.Path(sys.argv[3])
rows=[m.group(2) for m in re.finditer(r'(?ms)^\s*GPU(\d+):[ \t]*\n(.*?)(?=^\s*GPU\d+:|\Z)',s) if int(m.group(1))==index];assert len(rows)==1
b=rows[0];assert re.search(r'deviceType\s*=\s*PHYSICAL_DEVICE_TYPE_CPU\b',b);name=re.search(r'deviceName\s*=\s*(.+)',b).group(1).strip();assert re.search(r'llvmpipe|lavapipe',name,re.I)
for arm in ('stock','light','rubber','both'):
 p=raw/arm;assert (p/'exit-status.txt').read_text().strip()=='0';r=json.loads((p/'report.json').read_text());g=(p/'godot.log').read_text(errors='replace')
 actual=r['adapter'].strip();assert actual and (actual==name or actual in name or name in actual);assert any(actual.lower() in l.lower() and 'vulkan' in l.lower() and re.search(r'device #'+str(index)+r'\b',l,re.I) for l in g.splitlines());print(arm,'actual selected CPU Vulkan index/device:',index,name,'Godot adapter',actual)
PY
python3 godot/tools/verify_garage_studio_native_art_review.py "$raw" > "$raw/independent-art-gate.log" 2>&1
snap after-verifier
