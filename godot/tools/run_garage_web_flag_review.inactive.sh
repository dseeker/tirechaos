#!/usr/bin/env bash
# Inactive isolated actual Web gate. Never invoke formal/main or retry.
set -euo pipefail
: "${GARAGE_WEB_FLAG_SOURCE:?pin source commit}"
: "${GARAGE_WEB_FLAG_TREE:?pin source tree}"
: "${GARAGE_WEB_FLAG_BRANCH:?pin unique review branch}"
: "${GARAGE_WEB_FLAG_WORKFLOW:?pin workflow-only child path}"
: "${RUNNER_TEMP:?hosted runner only}"
[[ "${GITHUB_EVENT_NAME:-}" = push && "${GITHUB_RUN_ATTEMPT:-}" = 1 && "${GITHUB_REF:-}" = "$GARAGE_WEB_FLAG_BRANCH" ]]
raw="$RUNNER_TEMP/garage-web-flag-raw";mkdir -p "$raw"
finalize(){
  local rc=$? guard=0;set +e
  git diff --binary HEAD -- > "$raw/final-tracked.patch" || guard=1
  git diff --binary --cached HEAD -- > "$raw/final-staged.patch" || guard=1
  git status --short --untracked-files=all > "$raw/final-status.txt" || guard=1
  test ! -s "$raw/final-tracked.patch" && test ! -s "$raw/final-staged.patch" || guard=1
  printf '%s\n' "$guard" > "$raw/final-source-guard.txt"
  if [[ "$rc" = 0 && "$guard" != 0 ]];then rc=1;fi
  printf '%s\n' "$rc" > "$raw/final-exit.txt";trap - EXIT;exit "$rc"
}
trap finalize EXIT
snap(){ git diff --binary HEAD -- > "$raw/$1-tracked.patch";git diff --binary --cached HEAD -- > "$raw/$1-staged.patch";git status --short --untracked-files=all > "$raw/$1-status.txt";test ! -s "$raw/$1-tracked.patch";test ! -s "$raw/$1-staged.patch"; }
test "$(git rev-parse HEAD^)" = "$GARAGE_WEB_FLAG_SOURCE"
test "$(git rev-parse "$GARAGE_WEB_FLAG_SOURCE^{tree}")" = "$GARAGE_WEB_FLAG_TREE"
test "$(git diff --name-only HEAD^ HEAD)" = "$GARAGE_WEB_FLAG_WORKFLOW"
test "$(git hash-object godot/assets/impact_fx/contact_chips.png.import)" = e2fa88fc85c6b9459a0ccd31320f733e9c3d10f3
snap pre-setup
export GODOT_CI_BIN="$RUNNER_TEMP/godot-ci/bin" XDG_DATA_HOME="$RUNNER_TEMP/godot-ci/data"
export PATH="$GODOT_CI_BIN:$PATH"
mkdir -p "$RUNNER_TEMP/garage-web-flag-runtime";chmod 700 "$RUNNER_TEMP/garage-web-flag-runtime";export XDG_RUNTIME_DIR="$RUNNER_TEMP/garage-web-flag-runtime"
bash godot/tools/install_godot_ci.sh > "$raw/setup.log" 2>&1
godot --version > "$raw/godot-version.txt";grep -F '4.8.stable.official.6b1d9928d' "$raw/godot-version.txt"
exe="$(realpath "$(command -v godot)")";sha256sum "$exe" > "$raw/godot-executable.sha256"
test "$(cut -d' ' -f1 "$raw/godot-executable.sha256")" = 282e94c68452b889e85f8ce42bc08ddc3bab8fce0633c567ddd4856c02e1942a
snap pre-import
rc=0;timeout --signal=TERM --kill-after=10 300 godot --headless --path godot --editor --import --quit > "$raw/import.log" 2>&1 || rc=$?
printf '%s\n' "$rc" > "$raw/import-exit-status.txt";snap post-import;test "$rc" = 0
if grep -Ei 'SCRIPT ERROR:|Parse Error|Shader compilation failed|shader error' "$raw/import.log";then exit 1;fi
snap pre-export
dist="$RUNNER_TEMP/garage-web-flag-dist";stage="$RUNNER_TEMP/garage-web-flag-stage"
rc=0;timeout --signal=TERM --kill-after=10 600 python3 godot/tools/build_web.py --world-preview --output "$dist" --stage-dir "$stage" > "$raw/export.log" 2>&1 || rc=$?
printf '%s\n' "$rc" > "$raw/export-exit-status.txt";snap post-export;test "$rc" = 0
if grep -Ei 'SCRIPT ERROR:|Parse Error|Shader compilation failed|shader error' "$raw/export.log";then exit 1;fi
cp "$dist/build-manifest.json" "$raw/build-manifest.json";sha256sum "$dist/index.wasm" "$dist/index.js" "$dist/index.pck" > "$raw/export-critical-sha256.txt"
test "$(sha256sum "$dist/index.wasm" | cut -d' ' -f1)" = ff9a6dd128625680e56144c68144397c3ae8118f7b4af23ade85e5adee4446e0
test "$(sha256sum "$dist/index.js" | cut -d' ' -f1)" = c430d0e8fbfdbb756b1809ef7b5bb5a3131325ed100bd23c8ff9f353129bbd16
python3 godot/tools/verify_garage_web_flag_packed_helpers.py "$dist/index.pck" "$stage" "$raw/packed-helpers" > "$raw/packed-helper-verification.log" 2>&1
snap pre-browser
venv="$RUNNER_TEMP/garage-web-flag-venv";python3 -m venv "$venv";"$venv/bin/pip" install playwright==1.62.0 > "$raw/browser-install.log" 2>&1
if ! command -v google-chrome && ! command -v chromium;then "$venv/bin/python" -m playwright install chromium >> "$raw/browser-install.log" 2>&1;fi
rc=0;timeout --signal=TERM --kill-after=10 1200 "$venv/bin/python" godot/tools/test_garage_detail_flags_web.py --dist "$dist" --out "$raw/browser" > "$raw/browser-driver.log" 2>&1 || rc=$?
printf '%s\n' "$rc" > "$raw/browser-exit-status.txt";snap post-browser;test "$rc" = 0
grep -F 'ACTUAL FULL WEB GUI FLAG MATRIX / SAVED OFF / TRUE SCALE AND DETAIL PASSED' "$raw/browser-driver.log"
