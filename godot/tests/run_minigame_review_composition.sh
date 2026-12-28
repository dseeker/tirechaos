#!/usr/bin/env bash
# Real local Godot 4.8 headless checks in isolated output directories.
# Usage: bash tests/run_minigame_review_composition.sh ./review-evidence
# No remote calls, rendering, deployment or ordinary user:// saves.
set -euo pipefail
# This isolation contract was actually verified on Linux Godot. Do not run
# on a platform whose user:// resolver may ignore XDG_DATA_HOME.
if [[ $(uname -s) != Linux ]]; then echo "Use an isolated Linux test workspace; user:// isolation must be verified separately on this platform." >&2; exit 2; fi
if [[ $# != 1 ]]; then echo 'Usage: bash tests/run_minigame_review_composition.sh OUTPUT_DIR' >&2; exit 2; fi
mkdir -p "$1"
out=$(cd "$1" && pwd)
cd "$(dirname "$0")/.."
mkdir -p "$out/logs" "$out/traces"
godot_bin=${GODOT:-godot}
pos=(--bowling-rack-coherence-review --speed-intentional-launch-review --derby-varied-terrain-review --derby-safe-time-review --artist-chain-goals-review --ring-landing-goal-review)
neg=(--no-bowling-rack-coherence-review --no-speed-intentional-launch-review --no-derby-varied-terrain-review --no-derby-safe-time-review --no-artist-chain-goals-review --no-ring-landing-goal-review)
run(){
  local name=$1 script=$2; shift 2
  if [[ -e "$out/xdg-$name" || -e "$out/logs/$name.log" ]]; then echo "Output already exists: $name. Choose a new output directory." >&2; exit 2; fi
  echo "START $name"
  XDG_DATA_HOME="$out/xdg-$name" "$godot_bin" --headless --path . --fixed-fps 120 --script "tests/$script.gd" -- "$@" --trace="$out/traces/$name.jsonl" --trace-stride=120 > "$out/logs/$name.log" 2>&1
  echo "DONE $name"
}
run nav-active minigame_reviews_navigation_qa "${pos[@]}"
run nav-off minigame_reviews_navigation_qa
run nav-negative minigame_reviews_navigation_qa "${pos[@]}" "${neg[@]}"
run nav-mixed minigame_reviews_navigation_qa "${pos[@]}" --no-speed-intentional-launch-review --no-artist-chain-goals-review
run active-bowling bowling_rack_coherence_review "${pos[@]}"
run active-speed speed_intentional_launch_review "${pos[@]}"
run active-derby-terrain derby_varied_terrain_review "${pos[@]}"
run active-derby-time derby_safe_time_review "${pos[@]}"
run active-artist artist_chain_goals_review "${pos[@]}"
run active-ring ring_landing_goal_review "${pos[@]}"
run active-ring-manual manual_ring_progression_qa "${pos[@]}"
run off-advanced advanced_trials
run negative-advanced advanced_trials "${pos[@]}" "${neg[@]}"
run off-tire tire_trials
run negative-tire tire_trials "${pos[@]}" "${neg[@]}"
run off-long long_trials_course_qa
run negative-long long_trials_course_qa "${pos[@]}" "${neg[@]}"
run off-ring-manual manual_ring_progression_qa
run negative-ring-manual manual_ring_progression_qa "${pos[@]}" "${neg[@]}"
run derby-terrain-only derby_varied_terrain_review --derby-varied-terrain-review --derby-safe-time-review --no-derby-safe-time-review
run derby-time-only derby_safe_time_review --derby-safe-time-review --derby-varied-terrain-review --no-derby-varied-terrain-review
