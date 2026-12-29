#!/usr/bin/env bash
# One exact released v046 source close physical take. Never publishes or accepts marketing footage.
set -euo pipefail
T= S= RAW= DEVICE=software CANDIDATE=0
while [[ $# -gt 0 ]];do case "$1" in --tag) T="$2";shift 2;;--commit) S="$2";shift 2;;--out) RAW="$2";shift 2;;--device) DEVICE="$2";shift 2;;--candidate-review) CANDIDATE=1;shift;;*) exit 2;; esac;done
[[ "$T" == v0.4.6-preview && "$S" == 7ef186d38c6960791298cf261cbce48453a2468e && -n "$RAW" && ( "$DEVICE" == software || "$DEVICE" == current ) ]] || exit 2
[[ ! -e "$RAW" ]] || { echo 'Do not overwrite raw evidence';exit 2; }
ROOT=$(git rev-parse --show-toplevel);cd "$ROOT"; RAW=$(realpath -m "$RAW");mkdir -p "$RAW";exec > >(tee "$RAW/wrapper.log") 2>&1
TAKE=mapped-carton-impact
summary(){
 python3 - "$RAW" "$T" "$S" "$CANDIDATE" <<'PY'
import json,pathlib,sys
r=pathlib.Path(sys.argv[1]);p=r/'mapped-carton-impact'/'capture.json';v=p.parent/'independent-verification.json';ok=False
if p.is_file() and v.is_file():
 try:
  q=json.loads(p.read_text());w=json.loads(v.read_text());ok=q.get('source_commit')==sys.argv[3] and q.get('release_tag')==sys.argv[2] and q.get('technical_gate_passed') is True and q.get('editorial_accepted') is False and w.get('pass') is True
 except (OSError,ValueError):pass
(r/'capture-summary.json').write_text(json.dumps({'format':1,'release_tag':sys.argv[2],'source_commit':sys.argv[3],'editorial_accepted':False,'availability':'candidate' if sys.argv[4]=='1' else 'released','public_media_eligible':False if not ok or sys.argv[4]=='1' else True,'technical_qualified_take_count':int(ok),'available_categories':['physical-impact'] if ok else [],'missing_categories':[] if ok else ['physical-impact'],'captures':[{'take':'mapped-carton-impact','status':'technical-pass' if ok else 'technical-red-or-pending','capture':str(p.relative_to(r)) if p.is_file() else None}]},indent=2)+'\n')
PY
}
trap 'rc=$?; summary; exit "$rc"' EXIT
# Candidate review may run before publication on immutable exact source.
# Public media mode separately requires exact published tag; never label a
# candidate raw artifact as released just because proposed tag text matches.
[[ $(git rev-parse "$S^{tree}") == 0b3aa9684717577b427af6a0cca3e14f934719f2 ]]
mode_flags=();verify_mode=()
if [[ "$CANDIDATE" == 1 ]];then
 mode_flags+=(--candidate-review);verify_mode+=(--candidate-review)
 printf '%s\n' 'availability=candidate' 'public_release_tag_verified=false' > "$RAW/publication-state.txt"
else
 [[ $(git rev-parse --verify "$T^{commit}") == "$S" ]]
 mode_flags+=(--showcase-public-release-verified)
 printf '%s\n' 'availability=released' 'public_release_tag_verified=true' > "$RAW/publication-state.txt"
fi
ACTUAL=$(git rev-parse HEAD);[[ $(git merge-base "$S" "$ACTUAL") == "$S" ]]
git diff --name-only "$S" HEAD > "$RAW/release-overlay-paths.txt"
python3 - "$RAW/release-overlay-paths.txt" <<'PY'
import sys
allowed={'godot/tests/showcase_v046_carton_route.gd','godot/tests/showcase_v046_mapped_carton_take.gd','godot/tests/showcase_capture_clock.gd','godot/tests/showcase_lens_observer.gd','godot/tools/capture_v046_showcase.sh','godot/tools/verify_v046_showcase.py','godot/docs/RELEASE-SHOWCASE-V046-MAPPED-CARTON.md','.github/workflows/held-v046-mapped-carton-native-qa.yml'}
paths=set(open(sys.argv[1]).read().splitlines());assert paths<=allowed,f'Unexpected release overlay: {paths-allowed}'
PY
printf 'release=%s\nrelease_commit=%s\nrelease_tree=%s\ncapture_head=%s\ncapture_tree=%s\n' "$T" "$S" "$(git rev-parse "$S^{tree}")" "$ACTUAL" "$(git rev-parse HEAD^{tree})" > "$RAW/source-identity.txt"
snapshot(){ local stage="$1";git diff --binary HEAD -- > "$RAW/$stage-tracked.patch";git diff --binary --cached HEAD -- > "$RAW/$stage-staged.patch";git status --porcelain --untracked-files=all > "$RAW/$stage-status.txt";[[ ! -s "$RAW/$stage-tracked.patch" && ! -s "$RAW/$stage-staged.patch" ]]; }
# v046 source already commits the known generated contact atlas import UID;
# no tracked source change allowance in this version-specific wrapper.
snapshot preimport
GODOT=${GODOT:-godot};GODOT=$(command -v "$GODOT");printf '%s  %s\n' 282e94c68452b889e85f8ce42bc08ddc3bab8fce0633c567ddd4856c02e1942a "$GODOT" | sha256sum -c -;sha256sum "$GODOT" > "$RAW/editor-executable.sha256";"$GODOT" --version > "$RAW/editor-version.txt"
export XDG_RUNTIME_DIR="$RAW/renderer-runtime";mkdir -m 700 "$XDG_RUNTIME_DIR"
IDX=${TC_CAPTURE_GPU_INDEX:-0}; DISPLAY_ARGS=()
if [[ "$DEVICE" == software ]];then
 command -v xvfb-run;command -v vulkaninfo;mkdir -p "$RAW/device-probes";SELECTED=;IDX=
 for icd in /usr/share/vulkan/icd.d/*.json;do
  [[ -f "$icd" ]] || continue
  log="$RAW/device-probes/$(basename "$icd").log"
  timeout 20 env VK_DRIVER_FILES="$icd" VK_ICD_FILENAMES="$icd" vulkaninfo --summary > "$log" 2>&1 || continue
  idx=$(python3 - "$log" <<'PY'
import pathlib,re,sys
s=pathlib.Path(sys.argv[1]).read_text(errors='replace')
for m in re.finditer(r'(?ms)^\s*GPU(\d+):[ \t]*\n(.*?)(?=^\s*GPU\d+:|\Z)',s):
 b=m.group(2)
 if re.search(r'deviceType\s*=\s*PHYSICAL_DEVICE_TYPE_CPU\b',b) and re.search(r'deviceName\s*=.*(?:llvmpipe|lavapipe)',b,re.I):print(m.group(1));break
PY
)
  if [[ -n "$idx" && -z "$SELECTED" ]];then SELECTED="$icd";IDX="$idx";cp "$log" "$RAW/selected-device.log";fi
 done
 [[ -n "$SELECTED" && -n "$IDX" ]] || exit 3
 export VK_DRIVER_FILES="$SELECTED" VK_ICD_FILENAMES="$SELECTED" LIBGL_ALWAYS_SOFTWARE=1
 DISPLAY_ARGS=(xvfb-run -a -s '-screen 0 1280x720x24 -nolisten tcp')
else
 [[ -n "${DISPLAY:-}" && "$IDX" =~ ^[0-9]+$ ]] || exit 3
 vulkaninfo --summary > "$RAW/selected-device.log" 2>&1
fi
TMP=$(mktemp -d);mkdir -p "$TMP/import/data" "$TMP/import/config" "$TMP/import/cache"
export XDG_DATA_HOME="$TMP/import/data" XDG_CONFIG_HOME="$TMP/import/config" XDG_CACHE_HOME="$TMP/import/cache"
if timeout --signal=TERM --kill-after=15 300 "$GODOT" --headless --editor --path godot --import --quit > "$RAW/import.log" 2>&1;then rc=0;else rc=$?;fi;echo "$rc">"$RAW/import-exit.txt";snapshot postimport;[[ "$rc" == 0 ]];! grep -Ei 'SCRIPT ERROR:|Shader compilation failed|shader error' "$RAW/import.log"
if timeout --signal=TERM --kill-after=5 30 "$GODOT" --headless --path godot --check-only --script res://tests/showcase_v046_mapped_carton_take.gd > "$RAW/parser.log" 2>&1;then rc=0;else rc=$?;fi;echo "$rc">"$RAW/parser-exit.txt";[[ "$rc" == 0 ]];! grep -Ei 'SCRIPT ERROR:|Shader compilation failed|shader error' "$RAW/parser.log"
flags=(--v04-world-preview --capture-mode --capture-stage=0 --regional-scale --irish-mapped-foothills --photogrammetry-detail --desktop-outdoor-contact-look --stable-regional-ground-stream --real-carton-material --surface-fx-textured --material-shard-tier --film-look --film-grade --film-focus --lens-effects --trace-stride=1)
printf '%s\n' "${flags[@]}" > "$RAW/requested-gameplay-profile.txt"
mkdir -p "$TMP/proof/data" "$TMP/proof/config" "$TMP/proof/cache" "$TMP/native/data" "$TMP/native/config" "$TMP/native/cache"
PROOF="$RAW/route-proof-$TAKE"
if XDG_DATA_HOME="$TMP/proof/data" XDG_CONFIG_HOME="$TMP/proof/config" XDG_CACHE_HOME="$TMP/proof/cache" timeout --signal=TERM --kill-after=10 120 "$GODOT" --headless --path godot --fixed-fps 30 --script res://tests/showcase_v046_mapped_carton_take.gd -- "${flags[@]}" --capture-dir="$PROOF" --capture-source-sha="$S" --capture-release-tag="$T" --trace="$PROOF/runtime.jsonl" --showcase-headless-route-proof --candidate-review > "$RAW/route.log" 2>&1;then rc=0;else rc=$?;fi;echo "$rc">"$RAW/route-exit.txt";snapshot after-route;[[ "$rc" == 0 ]];! grep -Ei 'SCRIPT ERROR:|Shader compilation failed|shader error' "$RAW/route.log"
python3 godot/tools/verify_v046_showcase.py --capture "$PROOF/route-proof.json" --route-proof --candidate-review --out "$RAW/independent-route.json" > "$RAW/independent-route.log" 2>&1
# Exactly one real native take after actual source route qualification. No retry or fake frame.
if XDG_DATA_HOME="$TMP/native/data" XDG_CONFIG_HOME="$TMP/native/config" XDG_CACHE_HOME="$TMP/native/cache" timeout --signal=TERM --kill-after=15 1000 "${DISPLAY_ARGS[@]}" "$GODOT" --path godot --rendering-method forward_plus --rendering-driver vulkan --gpu-index "$IDX" --display-driver x11 --audio-driver Dummy --resolution 1280x720 --fixed-fps 30 --script res://tests/showcase_v046_mapped_carton_take.gd -- "${flags[@]}" --capture-dir="$RAW/$TAKE" --capture-source-sha="$S" --capture-release-tag="$T" --trace="$RAW/$TAKE/runtime.jsonl" "${mode_flags[@]}" > "$RAW/$TAKE.log" 2>&1;then rc=0;else rc=$?;fi
mkdir -p "$RAW/$TAKE";echo "$rc">"$RAW/$TAKE/exit.txt";snapshot after-native
failed=0;[[ "$rc" == 0 ]] || failed=1
if [[ "$DEVICE" == software ]];then grep -Ei 'Vulkan.*(llvmpipe|lavapipe)' "$RAW/$TAKE.log" || failed=1;fi
if grep -Ei 'SCRIPT ERROR:|Shader compilation failed|shader error' "$RAW/$TAKE.log";then failed=1;fi
if [[ -f "$RAW/$TAKE/capture.json" ]];then python3 godot/tools/verify_v046_showcase.py --capture "$RAW/$TAKE/capture.json" --device "$DEVICE" "${verify_mode[@]}" --out "$RAW/$TAKE/independent-verification.json" > "$RAW/$TAKE/independent-verification.log" 2>&1 || failed=1;else failed=1;fi
rm -rf -- "$TMP";summary;exit "$failed"
