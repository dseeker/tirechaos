#!/usr/bin/env bash
# Exact actual native release-source takes. Never edits, accepts or publishes a trailer.
set -euo pipefail
TAG= SOURCE= RAW= SCENE= DEVICE=software VIEWS=skate,formation-drone,wide REQUIRE_SUN=0 QUALITY=3 ATMOSPHERE=0 STAGED=0 SOLAR=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --tag) TAG="$2"; shift 2;; --commit) SOURCE="$2"; shift 2;;
    --out) RAW="$2"; shift 2;; --scene) SCENE="$2"; shift 2;;
    --device) DEVICE="$2"; shift 2;;
    --views) VIEWS="$2"; shift 2;;
    --require-sun) REQUIRE_SUN=1; shift;;
    --staged-vista) STAGED=1; shift;;
    --solar-route) SOLAR=1; shift;;
    --quality) QUALITY="$2"; shift 2;;
    --atmosphere) ATMOSPHERE="$2"; shift 2;;
    *) echo "Unknown argument: $1" >&2; exit 2;;
  esac
done
[[ "$TAG" =~ ^v[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z0-9.]+)?$ && "$SOURCE" =~ ^[0-9a-f]{40}$ && -n "$RAW" ]] || exit 2
[[ "$DEVICE" == software || "$DEVICE" == current ]] || exit 2
[[ "$SCENE" =~ ^(industrial|irish|highland|dolomites|caldera|swiss|everest)$ ]] || exit 2
[[ "$VIEWS" =~ ^(skate|formation-drone|wide)(,(skate|formation-drone|wide)){0,2}$ ]] || exit 2
IFS=, read -ra CAMERAS <<< "$VIEWS"
[[ $(printf "%s\n" "${CAMERAS[@]}" | sort -u | wc -l) == "${#CAMERAS[@]}" ]] || exit 2
[[ "$STAGED" == 0 || ( "$SCENE" == everest && "$VIEWS" == wide ) ]] || exit 2
[[ "$SOLAR" == 0 || ( "$SCENE" == irish && "$VIEWS" == skate && "$ATMOSPHERE" == 1 ) ]] || exit 2
SUFFIX="";if [[ "$STAGED" == 1 ]];then SUFFIX=-staged;fi
if [[ "$SOLAR" == 1 ]];then SUFFIX=-solar;fi
[[ "$QUALITY" == 2 || "$QUALITY" == 3 ]] || exit 2
[[ "$ATMOSPHERE" =~ ^[012]$ ]] || exit 2
[[ ! -e "$RAW" ]] || { echo 'Do not overwrite a prior raw artifact' >&2; exit 2; }
ROOT=$(git rev-parse --show-toplevel); cd "$ROOT"
RAW=$(realpath -m "$RAW"); mkdir -p "$RAW"
exec > >(tee "$RAW/wrapper.log") 2>&1
PLANNED=(); for camera in "${CAMERAS[@]}";do PLANNED+=("scenery-$SCENE-$camera$SUFFIX");done
summary(){
  python3 - "$RAW" "$TAG" "$SOURCE" "${PLANNED[@]}" <<'PY'
import json,pathlib,sys
r=pathlib.Path(sys.argv[1]);tag,source=sys.argv[2:4];rows=[];good=[]
for take in sys.argv[4:]:
 p=r/take/'capture.json';status='pending-no-output';detail='Actual capture adapter or qualifying evidence pending';event=None
 if p.is_file():
  try:
   x=json.loads(p.read_text());event=x.get('event');review=r/take/'independent-verification.json'
   status='technical-pass' if review.is_file() and json.loads(review.read_text()).get('pass') is True and x.get('technical_gate_passed') is True and x.get('editorial_accepted') is False and x.get('source_commit')==source and x.get('release_tag')==tag and len(x.get('frames',[]))==150 else 'technical-red'
   detail='Actual source evidence available; editorial review separate' if status=='technical-pass' else str(x.get('diagnostics',{}).get('errors',[]))
  except (OSError,ValueError) as err:status='technical-red';detail=str(err)
 elif (r/take/'exit.txt').is_file():status='technical-red';detail='No native capture manifest; raw log retained'
 if status=='technical-pass':good.append(take)
 rows.append({'take':take,'status':status,'capture':str(p.relative_to(r)) if p.is_file() else None,'event':event,'details':detail})
(r/'capture-summary.json').write_text(json.dumps({'format':1,'release_tag':tag,'source_commit':source,'editorial_accepted':False,'technical_qualified_take_count':len(good),'available_categories':good,'missing_categories':[x for x in sys.argv[4:] if x not in good],'requested_categories':sys.argv[4:],'captures':rows},indent=2)+'\n')
PY
}
trap 'rc=$?; summary; exit "$rc"' EXIT
[[ $(git rev-parse --verify "${TAG}^{commit}") == "$SOURCE" ]]
ACTUAL=$(git rev-parse HEAD)
[[ $(git merge-base "$SOURCE" "$ACTUAL") == "$SOURCE" ]]
git diff --cached --exit-code HEAD -- > "$RAW/prestaged.patch"
git diff --exit-code HEAD -- > "$RAW/pretracked.patch"
git status --porcelain --untracked-files=all > "$RAW/prestatus.txt"
git diff --name-only "$SOURCE" "$ACTUAL" > "$RAW/release-overlay-paths.txt"
# Initial retrospective release: allow only this exact QA overlay, not shipping runtime.
python3 - "$RAW/release-overlay-paths.txt" <<'PY'
import sys
ALLOWED={'godot/tests/showcase_release_capture.gd','godot/tests/showcase_capture_clock.gd','godot/tests/showcase_everest_route.gd','godot/tools/capture_release_showcase.sh','godot/docs/RELEASE-SHOWCASE-CAPTURE.md','godot/tools/verify_release_showcase_capture.py','godot/tests/showcase_lens_observer.gd','godot/docs/RELEASE-SHOWCASE-LENS-VARIANTS.md','godot/tests/showcase_scene_camera_take.gd','godot/docs/RELEASE-SHOWCASE-SCENERY-CAMERAS.md','godot/docs/RELEASE-SHOWCASE-RELEASED-SCAN-PROFILE.md','.github/workflows/held-v045-release-showcase-native-qa.yml','godot/tools/capture_release_scenery_variants.sh','.github/workflows/held-v045-scenery-camera-pair-qa.yml','godot/docs/RELEASE-SHOWCASE-SCENERY-POSITIVE-VARIANTS.md'}
paths=set(open(sys.argv[1]).read().splitlines());assert paths<=ALLOWED,f'Non-QA release overlay: {paths-ALLOWED}'
PY
printf 'release=%s\nrelease_commit=%s\nrelease_tree=%s\ncapture_head=%s\ncapture_tree=%s\n' "$TAG" "$SOURCE" "$(git rev-parse "$SOURCE^{tree}")" "$ACTUAL" "$(git rev-parse HEAD^{tree})" > "$RAW/source-identity.txt"
for fp in godot/tests/showcase_scene_camera_take.gd godot/tests/showcase_release_capture.gd godot/tests/showcase_capture_clock.gd godot/tests/showcase_everest_route.gd godot/tools/capture_release_scenery_variants.sh godot/tools/capture_release_showcase.sh godot/tools/verify_release_showcase_capture.py godot/tests/showcase_lens_observer.gd; do git hash-object "$fp"; done > "$RAW/qa-source-blob-hashes.txt"
GODOT=${GODOT:-godot}
"$GODOT" --version > "$RAW/godot-version.txt";grep -E '^4\.8\.' "$RAW/godot-version.txt"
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
  [[ -n "$SELECTED" && -n "$IDX" ]] || { echo 'No actual selected CPU Vulkan renderer' >&2;exit 3; }
  export VK_DRIVER_FILES="$SELECTED" VK_ICD_FILENAMES="$SELECTED" LIBGL_ALWAYS_SOFTWARE=1
  printf 'driver_file=%s\ngpu_index=%s\n' "$SELECTED" "$IDX" > "$RAW/selected-device.txt"
  DISPLAY_ARGS=(xvfb-run -a -s '-screen 0 1280x720x24 -nolisten tcp')
else
  [[ -n "${DISPLAY:-}" && "$IDX" =~ ^[0-9]+$ ]] || exit 3
  vulkaninfo --summary > "$RAW/selected-device.log" 2>&1
fi
snapshot(){
 local name="$1";git diff --binary HEAD -- > "$RAW/$name.patch";git diff --binary --cached HEAD -- > "$RAW/$name-staged.patch";git status --porcelain --untracked-files=all > "$RAW/$name-status.txt"
 git diff --cached --exit-code HEAD -- || return 1
 local changed;changed=$(git diff --name-only HEAD --)
 if [[ -z "$changed" ]];then return 0;fi
 local f=godot/assets/impact_fx/contact_chips.png.import
 # One previously witnessed generated UID line, exact old/new blobs. No reset,
 # blanket ignore or allowance for changed game/asset source bytes.
 [[ "$changed" == "$f" && $(git rev-parse "HEAD:$f") == d0df3a8f773d4ffc1267204a3cb54470b0f4aaf0 && $(git hash-object "$f") == e2fa88fc85c6b9459a0ccd31320f733e9c3d10f3 ]] || { echo 'Unexpected tracked source mutation' >&2;return 1; }
 echo 'Only reviewed generated UID metadata; actual texture/other tracked bytes unchanged' >> "$RAW/import-metadata.txt"
}
TMP=$(mktemp -d)
# Generated profile/runtime data remains isolated from ordinary career saves.
mkdir "$TMP/data" "$TMP/config" "$TMP/cache"
export XDG_DATA_HOME="$TMP/data" XDG_CONFIG_HOME="$TMP/config" XDG_CACHE_HOME="$TMP/cache"
status=0
timeout --signal=TERM --kill-after=15 300 "$GODOT" --headless --editor --path godot --import --quit > "$RAW/import.log" 2>&1 || status=$?
printf '%s\n' "$status" > "$RAW/import-exit.txt";snapshot postimport;[[ "$status" == 0 ]] || exit "$status"
! grep -Ei 'SCRIPT ERROR:|Shader compilation failed|shader error' "$RAW/import.log"
status=0
timeout --signal=TERM --kill-after=5 30 "$GODOT" --headless --path godot --script res://tests/showcase_scene_camera_take.gd --check-only > "$RAW/check-only.log" 2>&1 || status=$?
printf '%s\n' "$status" > "$RAW/check-only-exit.txt";[[ "$status" == 0 ]] || exit "$status"

# Each native scene uses available released source flags; do not activate the
# known unstable Terrain3D software-renderer preview (runtime registry holds it).
flags=(--v04-world-preview --film-look --film-grade --film-focus --trace-stride=1 --showcase-quality="$QUALITY" --showcase-film-look --showcase-atmosphere="$ATMOSPHERE" --surface-fx-textured --material-shard-tier)
case "$SCENE" in
  industrial) ;;
  irish) flags+=(--capture-mode --regional-scale --irish-mapped-foothills --photogrammetry-detail --desktop-outdoor-contact-look --stable-regional-ground-stream --showcase-contact-shadows);;
  highland) flags+=(--capture-mode --regional-scale --photogrammetry-detail --desktop-outdoor-contact-look --stable-regional-ground-stream --showcase-contact-shadows);;
  dolomites) flags+=(--capture-mode --regional-scale --dolomite-geographic-native --photogrammetry-detail --stable-regional-ground-stream --showcase-contact-shadows);;
  caldera) flags+=(--capture-mode --regional-scale --caldera-eroded --caldera-lithofacies --caldera-lava-art-refined --photogrammetry-detail --showcase-contact-shadows);;
  swiss) flags+=(--true-scale-swiss --surveyed-cinema-lighting --photogrammetry-detail --showcase-contact-shadows);;
  everest) flags+=(--true-scale-everest --surveyed-cinema-lighting --everest-survey-relief --photogrammetry-detail --showcase-contact-shadows);;
esac
if [[ "$ATMOSPHERE" != 0 && "$SCENE" != irish && "$SCENE" != everest ]];then echo "Released active source atmosphere pilot is only wired for Ireland/Everest";exit 2;fi
if [[ "$REQUIRE_SUN" == 1 ]];then flags+=(--showcase-require-sun);fi
if [[ "$STAGED" == 1 ]];then flags+=(--showcase-staged-vista);fi
if [[ "$SOLAR" == 1 ]];then flags+=(--lens-effects --atmosphere-pilot-elevation=14 --atmosphere-pilot-analytic-only --showcase-require-sun --showcase-solar-route);fi
printf '%s\n' "${flags[@]}" > "$RAW/requested-scene-profile.txt"
failed=0
for camera in "${CAMERAS[@]}";do
  take="scenery-$SCENE-$camera$SUFFIX"
  proof="$RAW/route-proof-$take"
  mkdir -p "$TMP/$take-proof/data" "$TMP/$take-proof/config" "$TMP/$take-proof/cache"
  status=0
  XDG_DATA_HOME="$TMP/$take-proof/data" XDG_CONFIG_HOME="$TMP/$take-proof/config" XDG_CACHE_HOME="$TMP/$take-proof/cache" timeout --signal=TERM --kill-after=10 120 "$GODOT" --headless --path godot --fixed-fps 30 --script res://tests/showcase_scene_camera_take.gd -- "${flags[@]}" --showcase-region="$SCENE" --showcase-camera="$camera" --capture-dir="$proof" --capture-source-sha="$SOURCE" --capture-release-tag="$TAG" --trace="$proof/runtime.jsonl" --showcase-headless-route-proof > "$RAW/$take-route.log" 2>&1 || status=$?
  printf '%s\n' "$status" > "$RAW/$take-route-exit.txt";snapshot "after-$take-route"
  if [[ "$status" != 0 ]] || grep -Ei 'SCRIPT ERROR:|Shader compilation failed|shader error' "$RAW/$take-route.log";then
    mkdir -p "$RAW/$take";printf '%s\n' 'headless route did not qualify; no native capture attempted' > "$RAW/$take/exit.txt";failed=1;continue
  fi
  if ! python3 - "$proof/route-proof.json" "$SOURCE" "$TAG" "$SCENE" "$camera" "$STAGED" "$SOLAR" <<'PY'
import json,pathlib,sys,hashlib,math
p=pathlib.Path(sys.argv[1]);q=json.loads(p.read_text());e=q['event'];frames=q['frames']
assert q['source_commit']==sys.argv[2] and q['release_tag']==sys.argv[3] and q['world']==sys.argv[4] and q['camera_type']==sys.argv[5]
assert q['diagnostics']['headless_route_only'] is True and q['technical_gate_passed'] is False and q['staged'] is (sys.argv[6]=='1') and not q['diagnostics']['errors']
assert len(frames)==150 and all(b['physics_tick']>a['physics_tick'] for a,b in zip(frames,frames[1:]))
raw=p.parent/q['trace']['path'];assert hashlib.sha256(raw.read_bytes()).hexdigest()==q['trace']['sha256']
events=[json.loads(line) for line in raw.read_text().splitlines() if line.strip()]
x=next(x for x in events if x['seq']==e['seq'] and x['physics_tick']==e['physics_tick'] and x['event']==e['name'])
assert x['event']=='sample' and (math.sqrt(sum(v*v for v in x['data']['velocity'])) if 'velocity' in x['data'] else x['data']['speed'])>=(20 if q['staged'] else 8)
if q['staged']:
 assert q['expected_class']=='everest-vista' and x['data']['director']['camera']=='CLIFF REVEAL' and x['data']['director']['clearance_m']>22
 witness=q['staged_vista_witness'];assert witness['actual_vertical_drop_m']>20 and witness['actual_airborne_frames']>=34 and witness['camera_written'] is False and witness['target_written'] is False
assert frames[0]['physics_tick']<=e['physics_tick']<=frames[-1]['physics_tick'] and frames[-1]['observation']['actual_path_m']-q['capture_start_path_m']>12
if sys.argv[7]=='1':
 assert q['solar_route'] is True and q['world']=='irish' and q['camera_type']=='skate'
 witness=q['solar_route_witness']; gg=[r['observation']['solar_geometry'] for r in frames if r['observation']['solar_geometry']['visible'] is True]
 assert len(gg)>=20 and len(gg)==witness['actual_geometric_direct_sun_frames'] and all(z['on_sensor'] and z['direct_geometry_clear'] and abs(z['solar_elevation_deg']-14)<.3 for z in gg)
assert not (p.parent/'capture.json').exists()
print('PASS exact natural source route only',x)
PY
  then mkdir -p "$RAW/$take";printf '%s\n' 'independent route witness did not qualify' > "$RAW/$take/exit.txt";failed=1;continue;fi
  mkdir -p "$TMP/$take/data" "$TMP/$take/config" "$TMP/$take/cache"
  status=0
  XDG_DATA_HOME="$TMP/$take/data" XDG_CONFIG_HOME="$TMP/$take/config" XDG_CACHE_HOME="$TMP/$take/cache" timeout --signal=TERM --kill-after=15 1000 "${DISPLAY_ARGS[@]}" "$GODOT" --path godot --rendering-method forward_plus --rendering-driver vulkan --gpu-index "$IDX" --display-driver x11 --audio-driver Dummy --resolution 1280x720 --fixed-fps 30 --script res://tests/showcase_scene_camera_take.gd -- "${flags[@]}" --showcase-region="$SCENE" --showcase-camera="$camera" --capture-dir="$RAW/$take" --capture-source-sha="$SOURCE" --capture-release-tag="$TAG" --trace="$RAW/$take/runtime.jsonl" > "$RAW/$take.log" 2>&1 || status=$?
  mkdir -p "$RAW/$take";printf '%s\n' "$status" > "$RAW/$take/exit.txt"
  if [[ "$status" != 0 ]];then failed=1;fi
  if [[ "$DEVICE" == software ]] && ! grep -Ei 'Vulkan.*(llvmpipe|lavapipe)' "$RAW/$take.log";then failed=1;fi
  if grep -Ei 'SCRIPT ERROR:|Shader compilation failed|shader error' "$RAW/$take.log";then failed=1;fi
  snapshot "after-$take" || exit 1
  if [[ -s "$RAW/$take/capture.json" ]];then
    python3 godot/tools/verify_release_showcase_capture.py --capture "$RAW/$take/capture.json" --tag "$TAG" --commit "$SOURCE" --device "$DEVICE" --out "$RAW/$take/independent-verification.json" > "$RAW/$take/independent-verification.log" 2>&1 || failed=1
  else failed=1;fi
done
rm -rf -- "$TMP"
summary
exit "$failed"
