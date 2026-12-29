#!/usr/bin/env bash
# Inert, separately approved workflow-only child; never main or automatic retry.
set -euo pipefail
: "${GARAGE_REPLAY_SOURCE:?exact source pin}"
: "${GARAGE_REPLAY_TREE:?exact source tree pin}"
: "${GARAGE_REPLAY_BRANCH:?exact isolated branch pin}"
: "${GARAGE_REPLAY_WORKFLOW_PATH:?exact workflow location pin}"
: "${RUNNER_TEMP:?hosted runner only}"
[[ "${GITHUB_EVENT_NAME:-}" = push && "${GITHUB_RUN_ATTEMPT:-}" = 1 && "${GITHUB_REF:-}" = "$GARAGE_REPLAY_BRANCH" ]]
[[ "$GARAGE_REPLAY_WORKFLOW_PATH" = .github/workflows/held-garage-detail-composition-replay-v045.yml ]]
raw="$RUNNER_TEMP/garage-detail-composition-replay-raw";mkdir -p "$raw"
finalize() {
  local rc=$?;set +e
  git diff --binary HEAD -- > "$raw/final-tracked.patch"
  git diff --binary --cached HEAD -- > "$raw/final-staged.patch"
  git status --short --untracked-files=all > "$raw/final-status.txt"
  printf '%s\n' "$rc" > "$raw/final-exit.txt"
}
trap finalize EXIT
snap() {
  git diff --binary HEAD -- > "$raw/$1-tracked.patch"
  git diff --binary --cached HEAD -- > "$raw/$1-staged.patch"
  git status --short --untracked-files=all > "$raw/$1-status.txt"
  test ! -s "$raw/$1-tracked.patch";test ! -s "$raw/$1-staged.patch"
}
test "$(git rev-parse HEAD^)" = "$GARAGE_REPLAY_SOURCE"
test "$(git rev-parse "$GARAGE_REPLAY_SOURCE^{tree}")" = "$GARAGE_REPLAY_TREE"
test "$(git diff --name-only HEAD^ HEAD)" = "$GARAGE_REPLAY_WORKFLOW_PATH"
test "$(git hash-object godot/assets/impact_fx/contact_chips.png.import)" = e2fa88fc85c6b9459a0ccd31320f733e9c3d10f3
snap pre-setup
export GODOT_CI_BIN="$RUNNER_TEMP/godot-ci/bin" XDG_DATA_HOME="$RUNNER_TEMP/godot-ci/data"
export PATH="$GODOT_CI_BIN:$PATH"
mkdir -p "$RUNNER_TEMP/garage-replay-runtime";chmod 700 "$RUNNER_TEMP/garage-replay-runtime"
export XDG_RUNTIME_DIR="$RUNNER_TEMP/garage-replay-runtime"
bash godot/tools/install_godot_ci.sh > "$raw/setup.log" 2>&1
godot --version > "$raw/godot-version.txt";grep -F '4.8.stable.official.6b1d9928d' "$raw/godot-version.txt"
snap pre-import
status=0
timeout --signal=TERM --kill-after=10 300 godot --headless --editor --path godot --import --quit > "$raw/import.log" 2>&1 || status=$?
printf '%s\n' "$status" > "$raw/import-exit-status.txt";snap post-import;test "$status" = 0
! grep -Ei 'SCRIPT ERROR:|Parse Error|Shader compilation failed|shader error' "$raw/import.log"
snap pre-parser
status=0
timeout --signal=TERM --kill-after=10 60 godot --headless --path godot --check-only --script res://tests/garage_detail_controller_composition_qa.gd > "$raw/parser.log" 2>&1 || status=$?
printf '%s\n' "$status" > "$raw/parser-exit-status.txt";snap post-parser;test "$status" = 0
! grep -Ei 'SCRIPT ERROR:|Parse Error|Shader compilation failed|shader error' "$raw/parser.log"
run_arm() {
  local name=$1 script=$2 expected=$3;shift 3
  local iso="$RUNNER_TEMP/garage-replay-$name" arm="$raw/$name" rc=0
  mkdir -p "$iso/data" "$iso/config" "$iso/runtime" "$arm";chmod 700 "$iso/runtime"
  snap "$name-pre"
  printf '%s\n' "$script" "$expected" "$@" > "$arm/arguments.txt"
  timeout --signal=TERM --kill-after=10 120 env XDG_DATA_HOME="$iso/data" XDG_CONFIG_HOME="$iso/config" XDG_RUNTIME_DIR="$iso/runtime" godot --headless --path godot --script "res://tests/$script.gd" -- "$@" > "$arm/godot.log" 2>&1 || rc=$?
  printf '%s\n' "$rc" > "$arm/exit-status.txt"
  snap "$name-post"
}
run_arm 'composition-active' 'garage_detail_controller_composition_qa' '32' '--controller-menu-review'
run_arm 'composition-default' 'garage_detail_controller_composition_qa' '30'
run_arm 'composition-negative-central' 'garage_detail_controller_composition_qa' '30' '--controller-menu-review' '--no-controller-menu-review'
run_arm 'composition-negative-detail-active' 'garage_detail_controller_composition_qa' '5' '--controller-menu-review' '--no-garage-detail-view-review'
run_arm 'composition-negative-detail-default' 'garage_detail_controller_composition_qa' '5' '--no-garage-detail-view-review'
run_arm 'composition-active-1600' 'garage_detail_controller_composition_qa' '32' '--controller-menu-review' '--dimensions=1600x900'
run_arm 'composition-default-1600' 'garage_detail_controller_composition_qa' '30' '--dimensions=1600x900'
run_arm 'detail-independent-original-ui' 'garage_detail_view_ui_qa' '23'
run_arm 'detail-independent-original-ui-negative' 'garage_detail_view_ui_qa' '4' '--no-garage-detail-view-review'
run_arm 'geometry-active' 'garage_detail_studio_geometry_qa' '675' '--controller-menu-review'
run_arm 'fitting-support-active' 'garage_fitting_actual_support_qa' '106' '--controller-menu-review'
run_arm 'fitting-metadata-active' 'garage_fitting_preview_metadata_qa' '60' '--controller-menu-review'
run_arm 'composition-route-active' 'garage_route_context_qa' '48' '--controller-menu-review'
run_arm 'composition-route-default' 'garage_route_context_qa' '48'
run_arm 'composition-route-negative' 'garage_route_context_qa' '48' '--controller-menu-review' '--no-controller-menu-review'
run_arm 'composition-hud-active' 'navigation_input_interruption_probe' '51' '--controller-menu-review'
run_arm 'composition-hud-default' 'navigation_input_interruption_probe' '51'
run_arm 'composition-hud-negative' 'navigation_input_interruption_probe' '51' '--controller-menu-review' '--no-controller-menu-review'
python3 godot/tools/verify_garage_detail_composition_replay.py "$raw" godot/docs/evidence > "$raw/independent-gate.log" 2>&1
snap after-verifier
