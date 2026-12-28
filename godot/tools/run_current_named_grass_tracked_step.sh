#!/usr/bin/env bash
# Strict tracked-state evidence around a bounded guarded command; never
# restores, deletes or ignores a mutation. Outer watchdog owns its process group.
set -euo pipefail
phase="$1"; out="$2"; shift 2
[[ "$phase" =~ ^(import|native)$ ]]
mkdir -p "$out"
command_rc=not_started; tee_rc=not_started
record_tracked() {
  local label="$1" status_rc=0 patch_rc=0 staged_rc=0
  git status --porcelain --untracked-files=no > "$out/$phase-$label-tracked-status.txt" || status_rc=$?
  git diff --binary HEAD -- > "$out/$phase-$label-tracked.patch" || patch_rc=$?
  git diff --cached --binary HEAD -- > "$out/$phase-$label-staged.patch" || staged_rc=$?
  printf 'status_exit=%s\npatch_exit=%s\nstaged_exit=%s\n' "$status_rc" "$patch_rc" "$staged_rc" > "$out/$phase-$label-snapshot-exit.txt"
  [[ "$status_rc" = 0 && "$patch_rc" = 0 && "$staged_rc" = 0 ]]
}
clean_tracked() {
  local label="$1"
  [[ ! -s "$out/$phase-$label-tracked-status.txt" && ! -s "$out/$phase-$label-tracked.patch" && ! -s "$out/$phase-$label-staged.patch" ]]
}
finish() {
  local shell_rc="$?" snapshot_rc=0 dirty=0
  trap - EXIT; set +e
  record_tracked after || snapshot_rc=$?
  clean_tracked after || dirty=1
  printf 'command_exit=%s\ntee_exit=%s\nshell_exit=%s\nafter_snapshot_exit=%s\nafter_tracked_dirty=%s\n' "$command_rc" "$tee_rc" "$shell_rc" "$snapshot_rc" "$dirty" > "$out/$phase-exit.txt"
  if [[ "$snapshot_rc" != 0 || "$dirty" != 0 ]]; then echo "RED $phase tracked source changed or snapshot failed; raw retained" >&2; exit 1; fi
  exit "$shell_rc"
}
trap finish EXIT
record_tracked before
clean_tracked before || { echo "RED $phase tracked source already dirty; no command" >&2; exit 1; }
set +e
"$@" 2>&1 | tee "$out/$phase.log"
codes=("${PIPESTATUS[@]}"); command_rc="${codes[0]}"; tee_rc="${codes[1]}"
set -e
[[ "$command_rc" = 0 && "$tee_rc" = 0 ]] || exit 1
